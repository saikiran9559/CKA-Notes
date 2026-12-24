#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q12-storage-migration-job - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q12: PV data migration..."

kubectl create namespace project-disk --dry-run=client -o yaml | kubectl apply -f -
kubectl delete job migrate-data -n project-disk --ignore-not-found 2>/dev/null || true
kubectl delete pvc old-data-pvc new-data-pvc -n project-disk --ignore-not-found 2>/dev/null || true
kubectl delete pv old-data-pv new-data-pv --ignore-not-found 2>/dev/null || true

# plant source data on EVERY node (hostPath follows the pod)
STAMP="migration-payload-$(date +%s)"
echo "$STAMP" > /tmp/.mockc-q12-stamp
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  if [ "$N" = "$(hostname)" ]; then
    mkdir -p /opt/data-old /opt/data-new
    rm -rf /opt/data-new/* 2>/dev/null || true
    echo "$STAMP" > /opt/data-old/payload.txt
  else
    ssh -o StrictHostKeyChecking=no "$N" \
      "mkdir -p /opt/data-old /opt/data-new && rm -rf /opt/data-new/* ; echo '$STAMP' > /opt/data-old/payload.txt" 2>/dev/null \
      || echo "⚠️  could not prepare dirs on $N; continuing"
  fi
done

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: old-data-pv
spec:
  capacity:
    storage: 1Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: old-data
  hostPath:
    path: /opt/data-old
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: old-data-pvc
  namespace: project-disk
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: old-data
  resources:
    requests:
      storage: 1Gi
EOF

kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/old-data-pvc -n project-disk --timeout=60s

touch /tmp/.mockc-q12-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q12 ==="

check "new PV capacity 2Gi" "$(jp pv new-data-pv -o jsonpath='{.spec.capacity.storage}')" "2Gi"
check "new PV hostPath" "$(jp pv new-data-pv -o jsonpath='{.spec.hostPath.path}')" "/opt/data-new"
check "new PV class new-data" "$(jp pv new-data-pv -o jsonpath='{.spec.storageClassName}')" "new-data"
check "new PVC Bound" "$(jp pvc new-data-pvc -n project-disk -o jsonpath='{.status.phase}')" "Bound"
check "new PVC bound to new-data-pv" "$(jp pvc new-data-pvc -n project-disk -o jsonpath='{.spec.volumeName}')" "new-data-pv"

check "job completed" "$(jp job migrate-data -n project-disk -o jsonpath='{.status.succeeded}')" "1"
CLAIMS=$(jp job migrate-data -n project-disk -o jsonpath='{.spec.template.spec.volumes[*].persistentVolumeClaim.claimName}' | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')
check "job mounts both claims" "$CLAIMS" "new-data-pvc old-data-pvc"

# data check on the node the job pod actually ran on
STAMP=$(cat /tmp/.mockc-q12-stamp 2>/dev/null)
NODE=$(kubectl get pods -n project-disk -l job-name=migrate-data \
  -o jsonpath='{.items[0].spec.nodeName}' 2>/dev/null)
readnode(){ # $1 node, $2 path
  if [ "$1" = "$(hostname)" ]; then cat "$2" 2>/dev/null
  else ssh -o StrictHostKeyChecking=no "$1" "cat $2" 2>/dev/null; fi
}
if [ -n "$NODE" ]; then
  NEW=$(readnode "$NODE" /opt/data-new/payload.txt)
  OLD=$(readnode "$NODE" /opt/data-old/payload.txt)
  [ "$NEW" = "$STAMP" ] && ok "payload copied to the new volume (on $NODE)" \
                        || bad "payload missing/wrong on the new volume (on $NODE)"
  [ "$OLD" = "$STAMP" ] && ok "payload still on the old volume (copy, not move)" \
                        || bad "payload gone from the old volume"
else
  bad "cannot locate the migrate-data job pod to check the data"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q12..."
kubectl delete job migrate-data -n project-disk --ignore-not-found 2>/dev/null || true
kubectl delete namespace project-disk --ignore-not-found 2>/dev/null || true
kubectl delete pv old-data-pv new-data-pv --ignore-not-found 2>/dev/null || true
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  if [ "$N" = "$(hostname)" ]; then
    rm -rf /opt/data-old /opt/data-new
  else
    ssh -o StrictHostKeyChecking=no "$N" 'rm -rf /opt/data-old /opt/data-new' 2>/dev/null || true
  fi
done
rm -f /tmp/.mockc-q12-setup /tmp/.mockc-q12-stamp || true
echo "✅ Q12 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
