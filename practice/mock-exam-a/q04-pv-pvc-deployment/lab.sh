#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q04-pv-pvc-deployment - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q4: PV + PVC + Deployment..."

kubectl create namespace project-t230 --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete deploy earth-web -n project-t230 --ignore-not-found 2>/dev/null || true
kubectl delete pvc earth-pvc -n project-t230 --ignore-not-found 2>/dev/null || true
kubectl delete pv earth-pv --ignore-not-found 2>/dev/null || true

# the hostPath dir must exist on every node the pod could land on
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  if [ "$N" = "$(hostname)" ]; then
    sudo mkdir -p /Volumes/Data
  else
    ssh -o StrictHostKeyChecking=no "$N" 'mkdir -p /Volumes/Data' 2>/dev/null || \
      echo "⚠️  could not prepare /Volumes/Data on $N; continuing"
  fi
done

touch /tmp/.mock-q04-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q4 ==="

check "PV earth-pv capacity 2Gi"      "$(jp pv earth-pv -o jsonpath='{.spec.capacity.storage}')" "2Gi"
check "PV accessMode RWO"             "$(jp pv earth-pv -o jsonpath='{.spec.accessModes[0]}')" "ReadWriteOnce"
check "PV hostPath /Volumes/Data"     "$(jp pv earth-pv -o jsonpath='{.spec.hostPath.path}')" "/Volumes/Data"
check "PV has no storageClassName"    "$(jp pv earth-pv -o jsonpath='{.spec.storageClassName}')" ""

check "PVC earth-pvc is Bound"        "$(jp pvc earth-pvc -n project-t230 -o jsonpath='{.status.phase}')" "Bound"
check "PVC bound to earth-pv"         "$(jp pvc earth-pvc -n project-t230 -o jsonpath='{.spec.volumeName}')" "earth-pv"
check "PVC requests 2Gi"              "$(jp pvc earth-pvc -n project-t230 -o jsonpath='{.spec.resources.requests.storage}')" "2Gi"

check "Deployment image httpd:2-alpine" \
  "$(jp deploy earth-web -n project-t230 -o jsonpath='{.spec.template.spec.containers[0].image}')" "httpd:2-alpine"
check "Deployment has 2 ready replicas" \
  "$(jp deploy earth-web -n project-t230 -o jsonpath='{.status.readyReplicas}')" "2"
CLAIMS=$(jp deploy earth-web -n project-t230 \
  -o jsonpath='{.spec.template.spec.volumes[*].persistentVolumeClaim.claimName}')
case " $CLAIMS " in
  *" earth-pvc "*) ok "volume uses claim earth-pvc" ;;
  *) bad "volume uses claim earth-pvc (got: '${CLAIMS:-<none>}')" ;;
esac
MOUNTS=$(jp deploy earth-web -n project-t230 \
  -o jsonpath='{.spec.template.spec.containers[0].volumeMounts[*].mountPath}')
case " $MOUNTS " in
  *" /tmp/earth-data "*) ok "mounted at /tmp/earth-data" ;;
  *) bad "mounted at /tmp/earth-data (got: '${MOUNTS:-<none>}')" ;;
esac

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q4..."
kubectl delete deploy earth-web -n project-t230 --ignore-not-found 2>/dev/null || true
kubectl delete pvc earth-pvc -n project-t230 --ignore-not-found 2>/dev/null || true
kubectl delete pv earth-pv --ignore-not-found 2>/dev/null || true
kubectl delete namespace project-t230 --ignore-not-found 2>/dev/null || true
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  if [ "$N" = "$(hostname)" ]; then
    sudo rm -rf /Volumes/Data
  else
    ssh -o StrictHostKeyChecking=no "$N" 'rm -rf /Volumes/Data' 2>/dev/null || true
  fi
done
rm -f /tmp/.mock-q04-setup || true
echo "✅ Q4 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
