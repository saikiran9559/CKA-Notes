#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-3/04-rbac-resourcenames - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

NS=vault
AS="--as=system:serviceaccount:vault:reporter"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 3-4: single-secret access..."

kubectl delete namespace $NS --ignore-not-found --wait=true 2>/dev/null || true
rm -f /root/r3-4-allowed.txt /root/r3-4-denied.txt

kubectl create namespace $NS
kubectl create serviceaccount reporter -n $NS
kubectl create secret generic report-token -n $NS --from-literal=token=report-123
kubectl create secret generic db-root-pass -n $NS --from-literal=password=topsecret
kubectl create secret generic backup-key -n $NS --from-literal=key=abc

# prove the starting state: the SA can read nothing
[ "$(kubectl auth can-i get secret/report-token -n $NS $AS)" = "no" ] \
  || { echo "❌ ERROR: reporter already has access; reset failed."; exit 1; }

touch /tmp/.r3-4-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 3-4 ==="

RN=$(kubectl get role token-reader -n $NS -o jsonpath='{.rules[0].resourceNames[0]}' 2>/dev/null)
check "role restricts via resourceNames to report-token" "$RN" "report-token"
VERBS=$(kubectl get role token-reader -n $NS -o jsonpath='{.rules[*].verbs[*]}' 2>/dev/null)
echo "$VERBS" | grep -qw get && ok "verb get granted" || bad "verb get missing"
echo "$VERBS" | grep -qwE 'list|watch|\*' \
  && bad "role grants list/watch/*; least privilege violated" \
  || ok "no list/watch/* in the role"

SUBJ=$(kubectl get rolebinding token-reader-binding -n $NS \
  -o jsonpath='{.subjects[0].kind}/{.subjects[0].namespace}/{.subjects[0].name}' 2>/dev/null)
check "binding subject ServiceAccount/vault/reporter" "$SUBJ" "ServiceAccount/vault/reporter"

check "can get report-token"   "$(kubectl auth can-i get secret/report-token -n $NS $AS 2>/dev/null)" "yes"
check "can NOT get db-root-pass" "$(kubectl auth can-i get secret/db-root-pass -n $NS $AS 2>/dev/null)" "no"
check "can NOT list secrets"   "$(kubectl auth can-i list secrets -n $NS $AS 2>/dev/null)" "no"

grep -q 'yes' /root/r3-4-allowed.txt 2>/dev/null \
  && ok "allowed evidence written" || bad "/root/r3-4-allowed.txt missing yes"
grep -q 'no' /root/r3-4-denied.txt 2>/dev/null \
  && ok "denied evidence written" || bad "/root/r3-4-denied.txt missing no"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 3-4..."
kubectl delete namespace $NS --ignore-not-found 2>/dev/null || true
rm -f /root/r3-4-allowed.txt /root/r3-4-denied.txt /tmp/.r3-4-setup || true
echo "✅ Drill 3-4 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
