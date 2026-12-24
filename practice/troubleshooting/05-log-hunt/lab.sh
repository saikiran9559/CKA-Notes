#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# troubleshooting/05-log-hunt - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 05 setup: deterministic logs (25 ERROR lines among 50)
# plus one crash-looper among three web pods.
set -euo pipefail

echo "🔧 Setting up scenario 05: log hunt..."

kubectl create namespace loghunt --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod app-logger web-1 web-2 web-3 -n loghunt \
  --ignore-not-found --force --grace-period=0 2>/dev/null || true
rm -f /root/errors.txt /root/broken.txt

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: app-logger
  namespace: loghunt
spec:
  containers:
  - name: app
    image: busybox:1.36
    command:
    - sh
    - -c
    - |
      i=1
      while [ $i -le 50 ]; do
        if [ $((i % 2)) -eq 0 ]; then
          echo "ERROR request $i failed: upstream timeout"
        else
          echo "INFO request $i ok"
        fi
        i=$((i + 1))
      done
      sleep 3600
---
apiVersion: v1
kind: Pod
metadata:
  name: web-1
  namespace: loghunt
spec:
  containers:
  - name: web
    image: busybox:1.36
    command: ["sleep", "3600"]
---
apiVersion: v1
kind: Pod
metadata:
  name: web-2
  namespace: loghunt
spec:
  containers:
  - name: web
    image: busybox:1.36
    command: ["sh", "-c", "echo FATAL: config /etc/web/app.conf missing; exit 1"]
---
apiVersion: v1
kind: Pod
metadata:
  name: web-3
  namespace: loghunt
spec:
  containers:
  - name: web
    image: busybox:1.36
    command: ["sleep", "3600"]
EOF

kubectl wait --for=condition=Ready pod/app-logger pod/web-1 pod/web-3 -n loghunt --timeout=120s

# prove the crash-looper is crash-looping
echo "⏳ waiting for web-2 to start crash-looping..."
for i in $(seq 1 12); do
  RESTARTS=$(kubectl get po web-2 -n loghunt -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null || echo 0)
  [ "${RESTARTS:-0}" -ge 1 ] && break
  sleep 5
done
if [ "${RESTARTS:-0}" -lt 1 ]; then
  echo "❌ ERROR: web-2 has not restarted yet; rerun setup or wait a moment."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get po -n loghunt
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 05 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying scenario 05 ==="

if [ -f /root/errors.txt ]; then
  TOTAL=$(wc -l < /root/errors.txt | tr -d ' ')
  ERRS=$(grep -c "ERROR" /root/errors.txt || true)
  NOISE=$(grep -vc "ERROR" /root/errors.txt || true)
  [ "$ERRS" = "25" ] && ok "errors.txt has all 25 ERROR lines" \
                     || bad "errors.txt has $ERRS ERROR lines (want 25)"
  [ "$NOISE" = "0" ] && ok "errors.txt has no non-ERROR lines" \
                     || bad "errors.txt contains $NOISE non-ERROR line(s)"
else
  bad "/root/errors.txt missing"
fi

if [ -f /root/broken.txt ]; then
  NAME=$(tr -d '[:space:]' < /root/broken.txt)
  [ "$NAME" = "web-2" ] && ok "broken.txt names web-2" \
                        || bad "broken.txt says '$NAME' (want web-2)"
else
  bad "/root/broken.txt missing"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 05 cleanup
set -u
echo "🧹 Cleaning up scenario 05..."
kubectl delete namespace loghunt --ignore-not-found 2>/dev/null || true
rm -f /root/errors.txt /root/broken.txt
echo "✅ Scenario 05 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
