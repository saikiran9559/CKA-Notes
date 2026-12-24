#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q10-kube-proxy-iptables - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q10: kube-proxy rules..."

if ! kubectl -n kube-system get ds kube-proxy >/dev/null 2>&1; then
  echo "❌ This cluster runs WITHOUT kube-proxy (CNI in kube-proxy replacement mode)."
  echo "   SKIP Q10 on this playground."
  exit 1
fi

kubectl create namespace project-proxy --dry-run=client -o yaml | kubectl apply -f -
kubectl delete svc probe-web -n project-proxy --ignore-not-found 2>/dev/null || true
kubectl delete deploy probe-web -n project-proxy --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/10
rm -f /opt/course/10/mode.txt /opt/course/10/rules.txt

touch /tmp/.mockc-q10-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q10 ==="

TRUTH=$(kubectl -n kube-system get cm kube-proxy -o jsonpath='{.data.config\.conf}' 2>/dev/null \
  | grep '^mode:' | awk '{print $2}' | tr -d '"')
[ -z "$TRUTH" ] && TRUTH=iptables
GOT=$(tr -d '[:space:]' < /opt/course/10/mode.txt 2>/dev/null)
[ "$GOT" = "$TRUTH" ] && ok "mode.txt: $GOT" \
  || bad "mode.txt (got: '$GOT', config says: '$TRUTH')"

# deployment must still exist; service must be gone
R=$(kubectl get deploy probe-web -n project-proxy -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
[ "$R" = "1" ] && ok "deployment probe-web still running" \
               || bad "deployment probe-web not running (ready: '${R:-none}')"
if kubectl get svc probe-web -n project-proxy >/dev/null 2>&1; then
  bad "service probe-web still exists; final state is after-delete"
else
  ok "service probe-web deleted"
fi

F=/opt/course/10/rules.txt
if [ -s "$F" ] && grep -q 'KUBE-SERVICES\|KUBE-SVC' "$F" && grep -q 'probe-web' "$F"; then
  ok "rules.txt holds the service's KUBE rules"
else
  bad "rules.txt missing the KUBE-SERVICES rules for probe-web"
fi
if grep -q -- '--- after delete ---' "$F" 2>/dev/null; then
  AFTER=$(sed -n '/--- after delete ---/,$p' "$F" | grep -c 'probe-web')
  [ "$AFTER" -eq 0 ] && ok "after-delete section is clean (rules removed)" \
                     || bad "after-delete section still contains probe-web rules"
else
  bad "rules.txt lacks the '--- after delete ---' section"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q10..."
kubectl delete namespace project-proxy --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/10 || true
rm -f /tmp/.mockc-q10-setup || true
echo "✅ Q10 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
