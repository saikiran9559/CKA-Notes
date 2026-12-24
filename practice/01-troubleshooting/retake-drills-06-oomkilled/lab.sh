#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/06-oomkilled - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 6: OOM kills..."

kubectl create namespace project-mem --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy cache-warmer -n project-mem --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/r6
rm -f /opt/course/r6/reason.txt /opt/course/r6/exit-code.txt

# the app allocates a fixed ~200MB "cache" then idles; under a 128Mi
# limit the kernel OOM-kills PID 1 every start
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache-warmer
  namespace: project-mem
spec:
  replicas: 1
  selector:
    matchLabels: {app: cache-warmer}
  template:
    metadata:
      labels: {app: cache-warmer}
    spec:
      containers:
      - name: warmer
        image: python:3.12-alpine
        command:
        - python
        - -c
        - "cache = bytearray(200 * 1024 * 1024); print('cache warmed'); import time; time.sleep(86400)"
        resources:
          requests:
            cpu: 50m
            memory: 64Mi
          limits:
            cpu: 200m
            memory: 128Mi
EOF

# prove the fault: lastState must report OOMKilled
BROKEN=""
for i in $(seq 1 40); do
  R=$(kubectl get pods -n project-mem -l app=cache-warmer \
    -o jsonpath='{.items[0].status.containerStatuses[0].lastState.terminated.reason}' 2>/dev/null)
  [ "$R" = "OOMKilled" ] && { BROKEN=yes; break; }
  sleep 4
done
if [ -z "$BROKEN" ]; then
  echo "❌ ERROR: no OOMKilled observed; fault did not plant. Rerun setup."
  exit 1
fi

touch /tmp/.retake-r6-setup
echo ""
kubectl get pods -n project-mem
echo ""
echo "✅ Environment ready (OOM kills confirmed). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 6 ==="

grep -q 'OOMKilled' /opt/course/r6/reason.txt 2>/dev/null \
  && ok "reason.txt says OOMKilled" || bad "reason.txt missing or not OOMKilled"
[ "$(tr -d '[:space:]' < /opt/course/r6/exit-code.txt 2>/dev/null)" = "137" ] \
  && ok "exit-code.txt says 137" || bad "exit-code.txt missing or not 137"

D="deploy cache-warmer -n project-mem"
check "memory request 256Mi" "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory}')" "256Mi"
check "memory limit 512Mi" "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.limits.memory}')" "512Mi"
check "cpu request untouched" "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')" "50m"
check "cpu limit untouched" "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.limits.cpu}')" "200m"
check "1/1 ready" "$(jp $D -o jsonpath='{.status.readyReplicas}')" "1"

# stability: restart counter must not climb across a 20s window
POD=$(kubectl get pods -n project-mem -l app=cache-warmer \
  -o jsonpath='{.items[?(@.status.phase=="Running")].metadata.name}' 2>/dev/null | awk '{print $1}')
R1=$(jp pod "$POD" -n project-mem -o jsonpath='{.status.containerStatuses[0].restartCount}')
sleep 20
R2=$(jp pod "$POD" -n project-mem -o jsonpath='{.status.containerStatuses[0].restartCount}')
if [ -n "$R1" ] && [ "$R1" = "$R2" ]; then
  ok "restart counter stable ($R2)"
else
  bad "pod still restarting (count: ${R1:-?} -> ${R2:-?})"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 6..."
kubectl delete namespace project-mem --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/r6 || true
rm -f /tmp/.retake-r6-setup || true
echo "✅ Drill 6 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
