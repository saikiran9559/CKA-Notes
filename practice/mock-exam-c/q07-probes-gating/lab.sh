#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q07-probes-gating - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q7: probes..."

kubectl create namespace project-gate --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod gatekeeper -n project-gate --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete svc gatekeeper-svc -n project-gate --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/7
rm -f /opt/course/7/endpoints-before.txt

touch /tmp/.mockc-q07-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q7 ==="

P="pod gatekeeper -n project-gate"
check "startupProbe httpGet :80/" "$(jp $P -o jsonpath='{.spec.containers[0].startupProbe.httpGet.path}:{.spec.containers[0].startupProbe.httpGet.port}')" "/:80"
check "startupProbe failureThreshold 30" "$(jp $P -o jsonpath='{.spec.containers[0].startupProbe.failureThreshold}')" "30"
check "startupProbe periodSeconds 2" "$(jp $P -o jsonpath='{.spec.containers[0].startupProbe.periodSeconds}')" "2"
check "livenessProbe httpGet :80/" "$(jp $P -o jsonpath='{.spec.containers[0].livenessProbe.httpGet.path}:{.spec.containers[0].livenessProbe.httpGet.port}')" "/:80"
RP=$(jp $P -o jsonpath='{.spec.containers[0].readinessProbe.exec.command[*]}')
check "readinessProbe exec cat /tmp/healthy" "$RP" "cat /tmp/healthy"
check "readinessProbe periodSeconds 5" "$(jp $P -o jsonpath='{.spec.containers[0].readinessProbe.periodSeconds}')" "5"

B=$(tr -d '[:space:]' < /opt/course/7/endpoints-before.txt 2>/dev/null)
check "endpoints-before.txt is 0" "$B" "0"

READY=$(jp $P -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')
check "pod is Ready now" "$READY" "True"

# ready via the file, not via removed/weakened probe
if kubectl -n project-gate exec gatekeeper -- cat /tmp/healthy >/dev/null 2>&1; then
  ok "/tmp/healthy exists inside the pod (readiness flipped the honest way)"
else
  bad "/tmp/healthy missing; readiness was not satisfied via the file"
fi

EP=$(kubectl get endpoints gatekeeper-svc -n project-gate -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
check "service has 1 endpoint" "$EP" "1"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q7..."
kubectl delete namespace project-gate --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/7 || true
rm -f /tmp/.mockc-q07-setup || true
echo "✅ Q7 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
