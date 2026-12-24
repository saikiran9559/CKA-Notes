#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-3/01-broken-kubeconfig - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

CFG=/root/exam-config.yaml

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 3-1: sabotaged kubeconfig..."

[ -f /etc/kubernetes/admin.conf ] || { echo "❌ ERROR: run on the controlplane."; exit 1; }
rm -f "$CFG"

cp /etc/kubernetes/admin.conf "$CFG"
kubectl --kubeconfig "$CFG" config rename-context \
  "$(kubectl --kubeconfig "$CFG" config current-context)" exam-ctx >/dev/null

# fault 1: inline CA swapped for a CA *path* that does not exist
sed -i '/certificate-authority-data:/d' "$CFG"
sed -i 's|server: https://|certificate-authority: /etc/kubernetes/pki/ca-wrong.crt\n    server: https://|' "$CFG"
# fault 2: wrong apiserver port
sed -i 's|:6443|:6553|' "$CFG"

# prove the fault
kubectl --kubeconfig "$CFG" get nodes >/dev/null 2>&1 \
  && { echo "❌ ERROR: broken kubeconfig still works; setup failed."; exit 1; }
kubectl get nodes >/dev/null 2>&1 \
  || { echo "❌ ERROR: default kubectl broken; aborting."; exit 1; }

touch /tmp/.r3-1-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 3-1 ==="

kubectl --kubeconfig "$CFG" get nodes >/dev/null 2>&1 \
  && ok "get nodes works through the repaired file" \
  || bad "kubectl --kubeconfig $CFG get nodes still fails"

check "current-context survived as exam-ctx" \
  "$(kubectl --kubeconfig "$CFG" config current-context 2>/dev/null)" "exam-ctx"

grep -q ':6553' "$CFG" 2>/dev/null \
  && bad "the wrong port 6553 is still in the file" \
  || ok "server port corrected"
grep -q 'ca-wrong.crt' "$CFG" 2>/dev/null \
  && bad "certificate-authority still points at ca-wrong.crt" \
  || ok "certificate authority corrected"

kubectl get nodes >/dev/null 2>&1 \
  && ok "default kubectl still healthy" \
  || bad "default kubectl broken; /root/.kube or admin.conf was touched"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 3-1..."
rm -f "$CFG" /tmp/.r3-1-setup || true
echo "✅ Drill 3-1 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
