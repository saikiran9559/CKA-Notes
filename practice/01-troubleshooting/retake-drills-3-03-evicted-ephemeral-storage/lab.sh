#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-3/03-evicted-ephemeral-storage - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

NS=batch

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 3-3: the eviction loop..."

kubectl delete namespace $NS --ignore-not-found --wait=true 2>/dev/null || true
rm -f /root/r3-3-reason.txt

kubectl create namespace $NS
# writes 60Mi to an emptyDir, then idles; the 20Mi ephemeral-storage
# limit guarantees the kubelet evicts it on its next usage scan
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: logwriter
  namespace: batch
spec:
  replicas: 1
  selector:
    matchLabels: {app: logwriter}
  template:
    metadata:
      labels: {app: logwriter}
    spec:
      containers:
      - name: writer
        image: busybox:1.36
        command: ["sh", "-c", "dd if=/dev/zero of=/scratch/work.dat bs=1M count=60 && sleep 999999"]
        resources:
          requests:
            ephemeral-storage: 20Mi
          limits:
            ephemeral-storage: 20Mi
        volumeMounts:
        - name: scratch
          mountPath: /scratch
      volumes:
      - name: scratch
        emptyDir: {}
EOF

# prove the fault: at least one pod must actually get EVICTED
echo "⏳ waiting for the kubelet to evict the first pod (up to ~2 min)..."
EVICTED=""
for _ in $(seq 1 40); do
  EVICTED=$(kubectl get pods -n $NS -o jsonpath='{range .items[*]}{.status.reason}{"\n"}{end}' 2>/dev/null | grep -c Evicted || true)
  [ "${EVICTED:-0}" -ge 1 ] && break
  sleep 3
done
[ "${EVICTED:-0}" -ge 1 ] || { echo "❌ ERROR: no eviction happened; setup failed."; exit 1; }

touch /tmp/.r3-3-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 3-3 ==="

REASON=$(tr -d '[:space:]' < /root/r3-3-reason.txt 2>/dev/null | tr 'A-Z' 'a-z')
check "status reason identified" "$REASON" "evicted"

LIMIT=$(kubectl get deploy logwriter -n $NS \
  -o jsonpath='{.spec.template.spec.containers[0].resources.limits.ephemeral-storage}' 2>/dev/null)
NUM=$(echo "$LIMIT" | grep -oE '^[0-9]+'); UNIT=$(echo "$LIMIT" | grep -oE '[A-Za-z]+$')
BIG=no
case "$UNIT" in
  Mi|M) [ "${NUM:-0}" -ge 100 ] && BIG=yes ;;
  Gi|G) [ "${NUM:-0}" -ge 1 ] && BIG=yes ;;
esac
[ "$BIG" = "yes" ] && ok "ephemeral-storage limit raised to $LIMIT" \
  || bad "limit '$LIMIT' too small for a 60Mi write (want >= 100Mi)"

READY=""
for _ in $(seq 1 20); do
  READY=$(kubectl get deploy logwriter -n $NS -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
  [ "$READY" = "1" ] && break
  sleep 3
done
check "logwriter ready" "$READY" "1"

if [ "$READY" = "1" ]; then
  POD=$(kubectl get pods -n $NS -l app=logwriter --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
  echo "⏳ 30s survival watch on $POD..."
  sleep 30
  kubectl get pod "$POD" -n $NS -o jsonpath='{.status.phase}' 2>/dev/null | grep -q Running \
    && ok "pod survived the watch window (no re-eviction)" \
    || bad "pod died again within 30s; the limit still does not fit the write"
else
  bad "skipping survival watch; deployment never became ready"
fi

FAILED=$(kubectl get pods -n $NS --field-selector=status.phase=Failed -o name 2>/dev/null | wc -l | tr -d ' ')
check "no leftover Failed/Evicted pods" "$FAILED" "0"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 3-3..."
kubectl delete namespace $NS --ignore-not-found 2>/dev/null || true
rm -f /root/r3-3-reason.txt /tmp/.r3-3-setup || true
echo "✅ Drill 3-3 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
