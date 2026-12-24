#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q12-pv-retain-released - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

LPP_URL="https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.30/deploy/local-path-storage.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q12: retain before decommission..."

kubectl apply -f "$LPP_URL"
kubectl rollout status -n local-path-storage deploy/local-path-provisioner --timeout=120s

# clean rerun leftovers, incl. a possibly retained PV from last run
kubectl delete namespace project-archive --ignore-not-found --wait=true 2>/dev/null || true
OLDPV=$(cat /tmp/.mockd-q12-pv 2>/dev/null || true)
[ -n "${OLDPV:-}" ] && kubectl delete pv "$OLDPV" --ignore-not-found 2>/dev/null || true
kubectl create namespace project-archive

mkdir -p /opt/course/12
rm -f /opt/course/12/retained.txt

STAMP="audit-evidence-$(date +%s)"
echo "$STAMP" > /tmp/.mockd-q12-stamp

kubectl apply -f - <<EOF
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: archive-pvc
  namespace: project-archive
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: local-path
  resources:
    requests:
      storage: 100Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: writer
  namespace: project-archive
spec:
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "echo '${STAMP}' > /archive/important.dat && sleep 1d"]
    volumeMounts:
    - name: archive
      mountPath: /archive
  volumes:
  - name: archive
    persistentVolumeClaim:
      claimName: archive-pvc
EOF

kubectl wait --for=condition=Ready pod/writer -n project-archive --timeout=180s
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/archive-pvc -n project-archive --timeout=60s

PV=$(kubectl get pvc archive-pvc -n project-archive -o jsonpath='{.spec.volumeName}')
echo "$PV" > /tmp/.mockd-q12-pv
kubectl get pv "$PV" -o jsonpath='{.spec.hostPath.path}' > /tmp/.mockd-q12-path
NODE=$(kubectl get pod writer -n project-archive -o jsonpath='{.spec.nodeName}')
echo "$NODE" > /tmp/.mockd-q12-node

# prove the dangerous default
POLICY=$(kubectl get pv "$PV" -o jsonpath='{.spec.persistentVolumeReclaimPolicy}')
if [ "$POLICY" != "Delete" ]; then
  echo "❌ ERROR: dynamic PV policy is '$POLICY', expected Delete; scenario pointless. Rerun setup."
  exit 1
fi

touch /tmp/.mockd-q12-setup
echo ""
echo "📋 PVC bound to PV $PV (reclaimPolicy Delete, data on $NODE)."
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q12 ==="

PV=$(cat /tmp/.mockd-q12-pv 2>/dev/null)
PATH_ON_NODE=$(cat /tmp/.mockd-q12-path 2>/dev/null)
NODE=$(cat /tmp/.mockd-q12-node 2>/dev/null)
STAMP=$(cat /tmp/.mockd-q12-stamp 2>/dev/null)

if ! kubectl get pv "$PV" >/dev/null 2>&1; then
  bad "PV $PV no longer exists; it was reclaimed (patched too late?)"
else
  ok "PV $PV still exists"
  check "reclaimPolicy Retain" "$(jp pv "$PV" -o jsonpath='{.spec.persistentVolumeReclaimPolicy}')" "Retain"
  check "status Released" "$(jp pv "$PV" -o jsonpath='{.status.phase}')" "Released"
fi

if kubectl get pvc archive-pvc -n project-archive >/dev/null 2>&1; then
  bad "PVC archive-pvc still exists; decommission not done"
else
  ok "PVC archive-pvc deleted"
fi

# data still on disk, on the node that hosted the pod
if [ "$NODE" = "$(hostname)" ]; then
  CONTENT=$(cat "$PATH_ON_NODE/important.dat" 2>/dev/null)
else
  CONTENT=$(ssh -o StrictHostKeyChecking=no "$NODE" "cat $PATH_ON_NODE/important.dat" 2>/dev/null)
fi
check "data intact on $NODE" "$CONTENT" "$STAMP"

F=/opt/course/12/retained.txt
if [ -s "$F" ] && grep -q "$PV" "$F" && grep -q "$PATH_ON_NODE" "$F"; then
  ok "retained.txt holds PV name and path"
else
  bad "retained.txt missing the PV name or hostPath"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q12..."
kubectl delete namespace project-archive --ignore-not-found 2>/dev/null || true
PV=$(cat /tmp/.mockd-q12-pv 2>/dev/null || true)
PATH_ON_NODE=$(cat /tmp/.mockd-q12-path 2>/dev/null || true)
NODE=$(cat /tmp/.mockd-q12-node 2>/dev/null || true)
[ -n "${PV:-}" ] && kubectl delete pv "$PV" --ignore-not-found 2>/dev/null || true
if [ -n "${PATH_ON_NODE:-}" ] && [ -n "${NODE:-}" ]; then
  if [ "$NODE" = "$(hostname)" ]; then rm -rf "$PATH_ON_NODE" 2>/dev/null || true
  else ssh -o StrictHostKeyChecking=no "$NODE" "rm -rf $PATH_ON_NODE" 2>/dev/null || true
  fi
fi
rm -rf /opt/course/12 || true
rm -f /tmp/.mockd-q12-setup /tmp/.mockd-q12-pv /tmp/.mockd-q12-path \
      /tmp/.mockd-q12-node /tmp/.mockd-q12-stamp || true
echo "✅ Q12 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
