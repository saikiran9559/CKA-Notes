#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# storage/05-released-pv-rebind - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 05 setup: binds a throwaway claim to keep-pv, deletes it,
# leaving the PV Released with a stale claimRef, then adds new-claim.
set -euo pipefail

echo "🔧 Setting up scenario 05: Released PV rebind..."

for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  if [ "$N" = "$(hostname)" ]; then
    sudo mkdir -p /mnt/keep
  else
    ssh -o StrictHostKeyChecking=no "$N" 'mkdir -p /mnt/keep' 2>/dev/null || true
  fi
done

kubectl create namespace rebind --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete pvc new-claim old-claim -n rebind --ignore-not-found 2>/dev/null || true
kubectl delete pv keep-pv --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: keep-pv
spec:
  capacity:
    storage: 1Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath:
    path: /mnt/keep
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: old-claim
  namespace: rebind
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  resources:
    requests:
      storage: 1Gi
EOF

echo "⏳ waiting for old-claim to bind..."
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/old-claim -n rebind --timeout=60s

# record the PV's identity so verify.sh can prove it was never recreated
kubectl get pv keep-pv -o jsonpath='{.metadata.uid}' > /tmp/.keep-pv-uid

# the deletion that strands the PV
kubectl delete pvc old-claim -n rebind

# the replacement claim with a PERFECT spec (the trap: spec is fine)
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: new-claim
  namespace: rebind
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  resources:
    requests:
      storage: 1Gi
EOF

# prove the fault landed
sleep 3
PV_PHASE=$(kubectl get pv keep-pv -o jsonpath='{.status.phase}')
PVC_PHASE=$(kubectl get pvc new-claim -n rebind -o jsonpath='{.status.phase}')
if [ "$PV_PHASE" != "Released" ] || [ "$PVC_PHASE" != "Pending" ]; then
  echo "❌ ERROR: expected PV Released + PVC Pending, got PV=$PV_PHASE PVC=$PVC_PHASE"
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get pv keep-pv
kubectl get pvc -n rebind
echo ""
echo "✅ Environment ready (new-claim confirmed Pending, PV Released). Start your timer!"
}

do_verify() {
# Scenario 05 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 05 ==="

check "PV keep-pv is Bound"            "$(jp pv keep-pv -o jsonpath='{.status.phase}')" "Bound"
check "PV claimRef points at new-claim" "$(jp pv keep-pv -o jsonpath='{.spec.claimRef.name}')" "new-claim"
check "PVC new-claim is Bound"         "$(jp pvc new-claim -n rebind -o jsonpath='{.status.phase}')" "Bound"
check "PVC bound to keep-pv"           "$(jp pvc new-claim -n rebind -o jsonpath='{.spec.volumeName}')" "keep-pv"

check "reclaim policy still Retain"    "$(jp pv keep-pv -o jsonpath='{.spec.persistentVolumeReclaimPolicy}')" "Retain"
check "capacity still 1Gi"             "$(jp pv keep-pv -o jsonpath='{.spec.capacity.storage}')" "1Gi"

# the no-recreate proof: UID must match the one recorded at setup
if [ -f /tmp/.keep-pv-uid ]; then
  check "ORIGINAL PV survived (UID unchanged)" "$(jp pv keep-pv -o jsonpath='{.metadata.uid}')" "$(cat /tmp/.keep-pv-uid)"
else
  bad "setup marker /tmp/.keep-pv-uid missing; rerun "bash lab.sh setup" before grading"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 05 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 05..."

kubectl delete pvc new-claim old-claim -n rebind --ignore-not-found 2>/dev/null || true
kubectl delete pv keep-pv --ignore-not-found 2>/dev/null || true
kubectl delete namespace rebind --ignore-not-found 2>/dev/null || true
rm -f /tmp/.keep-pv-uid

for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  if [ "$N" = "$(hostname)" ]; then
    sudo rm -rf /mnt/keep
  else
    ssh -o StrictHostKeyChecking=no "$N" 'rm -rf /mnt/keep' 2>/dev/null || true
  fi
done

echo "✅ Scenario 05 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
