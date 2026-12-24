#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q14-daemonset-update-strategy - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q14: DaemonSet update strategy..."

kubectl create namespace project-agent --dry-run=client -o yaml | kubectl apply -f -
kubectl delete ds node-agent -n project-agent --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/14
rm -f /opt/course/14/after-update.txt

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-agent
  namespace: project-agent
spec:
  updateStrategy:
    type: OnDelete
  selector:
    matchLabels: {app: node-agent}
  template:
    metadata:
      labels: {app: node-agent}
    spec:
      tolerations:
      - key: node-role.kubernetes.io/control-plane
        operator: Exists
        effect: NoSchedule
      containers:
      - name: agent
        image: busybox:1.36
        command: ["sh", "-c", "sleep 1d"]
EOF

kubectl rollout status -n project-agent ds/node-agent --timeout=120s

touch /tmp/.mockd-q14-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q14 ==="

GOT=$(tr -d '[:space:]' < /opt/course/14/after-update.txt 2>/dev/null)
check "after-update.txt is 0 (OnDelete froze the rollout)" "$GOT" "0"

D="ds node-agent -n project-agent"
check "strategy RollingUpdate" "$(jp $D -o jsonpath='{.spec.updateStrategy.type}')" "RollingUpdate"
check "maxUnavailable 1" "$(jp $D -o jsonpath='{.spec.updateStrategy.rollingUpdate.maxUnavailable}')" "1"
check "DS image busybox:1.37" "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].image}')" "busybox:1.37"

DESIRED=$(jp $D -o jsonpath='{.status.desiredNumberScheduled}')
UPDATED=$(jp $D -o jsonpath='{.status.updatedNumberScheduled}')
READY=$(jp $D -o jsonpath='{.status.numberReady}')
[ -n "$DESIRED" ] && [ "$UPDATED" = "$DESIRED" ] && [ "$READY" = "$DESIRED" ] \
  && ok "all $DESIRED pods updated and ready" \
  || bad "rollout incomplete (desired: $DESIRED, updated: ${UPDATED:-0}, ready: ${READY:-0})"

IMGS=$(kubectl get pods -n project-agent -l app=node-agent \
  -o jsonpath='{.items[*].spec.containers[0].image}' 2>/dev/null | tr ' ' '\n' | sort -u)
check "every live pod runs busybox:1.37" "$IMGS" "busybox:1.37"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q14..."
kubectl delete namespace project-agent --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/14 || true
rm -f /tmp/.mockd-q14-setup || true
echo "✅ Q14 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
