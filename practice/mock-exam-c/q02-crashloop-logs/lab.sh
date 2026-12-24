#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q02-crashloop-logs - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q2: CrashLoopBackOff..."

kubectl create namespace project-pay --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy payment -n project-pay --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/2
rm -f /opt/course/2/fatal.txt

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment
  namespace: project-pay
spec:
  replicas: 2
  selector:
    matchLabels: {app: payment}
  template:
    metadata:
      labels: {app: payment}
    spec:
      containers:
      - name: payment
        image: busybox:1.36
        command:
        - sh
        - -c
        - |
          echo "payment-service booting..."
          if [ -z "$PAYMENT_GATEWAY_TOKEN" ]; then
            echo "FATAL: required env PAYMENT_GATEWAY_TOKEN is not set, refusing to start" >&2
            exit 1
          fi
          echo "token accepted, serving"
          while true; do sleep 5; done
EOF

# prove the fault: CrashLoopBackOff must appear
BROKEN=""
for i in $(seq 1 30); do
  if kubectl get pods -n project-pay --no-headers 2>/dev/null | grep -q 'CrashLoopBackOff\|Error'; then
    BROKEN=yes; break
  fi
  sleep 3
done
if [ -z "$BROKEN" ]; then
  echo "❌ ERROR: no CrashLoopBackOff appeared; rerun setup."
  exit 1
fi

touch /tmp/.mockc-q02-setup
echo ""
kubectl get pods -n project-pay
echo ""
echo "✅ Environment ready (CrashLoopBackOff confirmed). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q2 ==="

if [ -s /opt/course/2/fatal.txt ] \
   && grep -q 'FATAL: required env PAYMENT_GATEWAY_TOKEN is not set' /opt/course/2/fatal.txt; then
  ok "fatal.txt holds the FATAL line"
else
  bad "fatal.txt missing or does not contain the FATAL log line"
fi

ENVV=$(jp deploy payment -n project-pay \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="PAYMENT_GATEWAY_TOKEN")].value}')
check "env PAYMENT_GATEWAY_TOKEN set on the deployment" "$ENVV" "tok-live-4242"

check "2 ready replicas" "$(jp deploy payment -n project-pay -o jsonpath='{.status.readyReplicas}')" "2"

# the FIXED pods must be stable: restartCount 0 on current pods
RC=$(kubectl get pods -n project-pay -l app=payment \
  -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.status.containerStatuses[0].restartCount}{"\n"}{end}' 2>/dev/null | sort -u)
check "fixed pods are stable (restartCount 0)" "$RC" "0"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q2..."
kubectl delete namespace project-pay --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/2 || true
rm -f /tmp/.mockc-q02-setup || true
echo "✅ Q2 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
