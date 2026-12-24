#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# storage/02-pvc-pending-fix - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: plants a PVC that can never bind the provided PV
# (two deliberate mismatches: storageClassName and oversized request).
set -euo pipefail

echo "🔧 Setting up scenario 02: Pending PVC..."

# prepare /mnt/logs on EVERY node: on multi-node playgrounds the pod
# lands on a worker, and stale app.log there would pollute reruns
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  if [ "$N" = "$(hostname)" ]; then
    sudo mkdir -p /mnt/logs
    sudo rm -f /mnt/logs/app.log
  else
    ssh -o StrictHostKeyChecking=no "$N" \
      'mkdir -p /mnt/logs && rm -f /mnt/logs/app.log' 2>/dev/null || \
      echo "⚠️  could not prepare /mnt/logs on $N (no ssh?); continuing"
  fi
done

kubectl create namespace fixit --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete pod log-writer -n fixit --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc logs-claim -n fixit --ignore-not-found 2>/dev/null || true
kubectl delete pv pv-logs --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-logs
spec:
  capacity:
    storage: 2Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath:
    path: /mnt/logs
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: logs-claim
  namespace: fixit
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: standard        # FAULT 1: PV says manual
  resources:
    requests:
      storage: 5Gi                  # FAULT 2: PV only has 2Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: log-writer
  namespace: fixit
spec:
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "while true; do echo $(date) log line >> /logs/app.log; sleep 3; done"]
    volumeMounts:
    - name: logs
      mountPath: /logs
  volumes:
  - name: logs
    persistentVolumeClaim:
      claimName: logs-claim
EOF

# prove the fault landed before calling it ready
sleep 3
PHASE=$(kubectl get pvc logs-claim -n fixit -o jsonpath='{.status.phase}')
if [ "$PHASE" != "Pending" ]; then
  echo "❌ ERROR: logs-claim is '$PHASE', expected Pending. A default-class"
  echo "   provisioner may have satisfied it; check 'kubectl get sc' and rerun."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get pv pv-logs
kubectl get pvc,pod -n fixit
echo ""
echo "✅ Environment ready (PVC confirmed Pending). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 02 ==="

check "PVC logs-claim is Bound"        "$(jp pvc logs-claim -n fixit -o jsonpath='{.status.phase}')" "Bound"
check "PVC bound to pv-logs"           "$(jp pvc logs-claim -n fixit -o jsonpath='{.spec.volumeName}')" "pv-logs"
check "PVC class fixed to manual"      "$(jp pvc logs-claim -n fixit -o jsonpath='{.spec.storageClassName}')" "manual"

REQ=$(jp pvc logs-claim -n fixit -o jsonpath='{.spec.resources.requests.storage}')
case "$REQ" in
  5Gi|"" ) bad "PVC request shrunk to fit the 2Gi PV (got: '${REQ:-<none>}')" ;;
  * )      ok  "PVC request shrunk to fit the 2Gi PV ($REQ)" ;;
esac

check "pod log-writer Running"         "$(jp pod log-writer -n fixit -o jsonpath='{.status.phase}')" "Running"

# PV untouched?
check "PV pv-logs still 2Gi"           "$(jp pv pv-logs -o jsonpath='{.spec.capacity.storage}')" "2Gi"
check "PV pv-logs still class manual"  "$(jp pv pv-logs -o jsonpath='{.spec.storageClassName}')" "manual"

# is the write path alive?
if kubectl exec log-writer -n fixit -- sh -c 'test -s /logs/app.log' 2>/dev/null; then
  ok "log lines are landing in /logs/app.log"
else
  bad "/logs/app.log empty or missing inside the pod"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 02..."

kubectl delete pod log-writer -n fixit --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc logs-claim -n fixit --ignore-not-found 2>/dev/null || true
kubectl delete pv pv-logs --ignore-not-found 2>/dev/null || true
kubectl delete namespace fixit --ignore-not-found 2>/dev/null || true

for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  if [ "$N" = "$(hostname)" ]; then
    sudo rm -rf /mnt/logs
  else
    ssh -o StrictHostKeyChecking=no "$N" 'rm -rf /mnt/logs' 2>/dev/null || true
  fi
done

echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
