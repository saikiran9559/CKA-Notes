#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# storage/01-static-pv-pvc - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: prepares the node directory and namespace only;
# building the PV/PVC/pod chain IS the exercise.
set -euo pipefail

echo "🔧 Setting up scenario 01: static PV, PVC, pod..."

# prepare /mnt/app-data on EVERY node: on multi-node playgrounds the
# pod lands on a worker, and the hostPath must be clean there too
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  if [ "$N" = "$(hostname)" ]; then
    sudo mkdir -p /mnt/app-data
    sudo rm -f /mnt/app-data/index.html
  else
    ssh -o StrictHostKeyChecking=no "$N" \
      'mkdir -p /mnt/app-data && rm -f /mnt/app-data/index.html' 2>/dev/null || \
      echo "⚠️  could not prepare /mnt/app-data on $N (no ssh?); continuing"
  fi
done

kubectl create namespace storage-task --dry-run=client -o yaml | kubectl apply -f -

# reset any previous attempt so reruns start clean
kubectl delete pod web -n storage-task --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc app-pvc -n storage-task --ignore-not-found 2>/dev/null || true
kubectl delete pv app-pv --ignore-not-found 2>/dev/null || true

echo ""
echo "📋 Namespace storage-task ready; /mnt/app-data prepared on the node."
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 01 ==="

check "PV app-pv capacity 1Gi"        "$(jp pv app-pv -o jsonpath='{.spec.capacity.storage}')" "1Gi"
check "PV app-pv accessMode RWO"      "$(jp pv app-pv -o jsonpath='{.spec.accessModes[0]}')" "ReadWriteOnce"
check "PV app-pv class manual"        "$(jp pv app-pv -o jsonpath='{.spec.storageClassName}')" "manual"
check "PV app-pv reclaim Retain"      "$(jp pv app-pv -o jsonpath='{.spec.persistentVolumeReclaimPolicy}')" "Retain"
check "PV app-pv hostPath /mnt/app-data" "$(jp pv app-pv -o jsonpath='{.spec.hostPath.path}')" "/mnt/app-data"

check "PVC app-pvc is Bound"          "$(jp pvc app-pvc -n storage-task -o jsonpath='{.status.phase}')" "Bound"
check "PVC app-pvc bound to app-pv (not a dynamic PV)" "$(jp pvc app-pvc -n storage-task -o jsonpath='{.spec.volumeName}')" "app-pv"
check "PVC app-pvc requests 500Mi"    "$(jp pvc app-pvc -n storage-task -o jsonpath='{.spec.resources.requests.storage}')" "500Mi"

check "pod web is Running"            "$(jp pod web -n storage-task -o jsonpath='{.status.phase}')" "Running"
check "pod web mounts claim app-pvc"  "$(jp pod web -n storage-task -o jsonpath='{.spec.volumes[?(@.persistentVolumeClaim.claimName=="app-pvc")].persistentVolumeClaim.claimName}')" "app-pvc"
MOUNT=$(jp pod web -n storage-task -o jsonpath='{.spec.containers[0].volumeMounts[?(@.mountPath=="/usr/share/nginx/html")].mountPath}')
check "mountPath /usr/share/nginx/html" "$MOUNT" "/usr/share/nginx/html"

# hostPath lives on the node the POD runs on; check there, not here
NODE=$(jp pod web -n storage-task -o jsonpath='{.spec.nodeName}')
if [ -z "$NODE" ]; then
  bad "pod web has no nodeName; cannot locate the hostPath"
elif [ "$NODE" = "$(hostname)" ]; then
  FOUND=$(sudo test -f /mnt/app-data/index.html && echo yes || echo no)
else
  FOUND=$(ssh -o StrictHostKeyChecking=no "$NODE" \
    'test -f /mnt/app-data/index.html && echo yes || echo no' 2>/dev/null)
fi
if [ "${FOUND:-no}" = "yes" ]; then
  ok "index.html landed on $NODE's disk (chain proven end to end)"
else
  bad "no /mnt/app-data/index.html on $NODE: the exec write never reached the hostPath"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 01..."

kubectl delete pod web -n storage-task --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc app-pvc -n storage-task --ignore-not-found 2>/dev/null || true
kubectl delete pv app-pv --ignore-not-found 2>/dev/null || true
kubectl delete namespace storage-task --ignore-not-found 2>/dev/null || true

for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  if [ "$N" = "$(hostname)" ]; then
    sudo rm -rf /mnt/app-data
  else
    ssh -o StrictHostKeyChecking=no "$N" 'rm -rf /mnt/app-data' 2>/dev/null || true
  fi
done

echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
