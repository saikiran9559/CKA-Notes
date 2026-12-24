#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q06-rbac-api-from-pod - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q6: RBAC + API from Pod..."

kubectl create namespace project-swan --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete pod api-contact -n project-swan --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete rolebinding secret-reader -n project-swan --ignore-not-found 2>/dev/null || true
kubectl delete role secret-reader -n project-swan --ignore-not-found 2>/dev/null || true
kubectl delete sa secret-reader -n project-swan --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/6
rm -f /opt/course/6/result.json

# a secret that should appear in the student's API response
kubectl -n project-swan create secret generic swan-credentials \
  --from-literal=user=swan --from-literal=pass=lake2026 \
  --dry-run=client -o yaml | kubectl apply -f -

touch /tmp/.mock-q06-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q6 ==="

kubectl get sa secret-reader -n project-swan >/dev/null 2>&1 \
  && ok "ServiceAccount secret-reader exists" \
  || bad "ServiceAccount secret-reader missing"

RES=$(jp role secret-reader -n project-swan -o jsonpath='{.rules[*].resources[*]}')
check "Role resources: secrets only" "$RES" "secrets"
VERBS=$(jp role secret-reader -n project-swan -o jsonpath='{.rules[*].verbs[*]}' | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')
check "Role verbs: get list only" "$VERBS" "get list"

check "RoleBinding roleRef" "$(jp rolebinding secret-reader -n project-swan -o jsonpath='{.roleRef.kind}/{.roleRef.name}')" "Role/secret-reader"
check "RoleBinding subject" "$(jp rolebinding secret-reader -n project-swan -o jsonpath='{.subjects[0].kind}/{.subjects[0].namespace}/{.subjects[0].name}')" "ServiceAccount/project-swan/secret-reader"

# live permission checks: can what it should, cannot what it should not
AS="system:serviceaccount:project-swan:secret-reader"
[ "$(kubectl auth can-i list secrets -n project-swan --as=$AS 2>/dev/null)" = "yes" ] \
  && ok "SA can list secrets in project-swan" || bad "SA cannot list secrets in project-swan"
[ "$(kubectl auth can-i delete secrets -n project-swan --as=$AS 2>/dev/null)" = "no" ] \
  && ok "SA cannot delete secrets (least privilege)" || bad "SA can delete secrets; too many verbs"
[ "$(kubectl auth can-i list configmaps -n project-swan --as=$AS 2>/dev/null)" = "no" ] \
  && ok "SA cannot list configmaps (least privilege)" || bad "SA can list configmaps; too many resources"

check "Pod api-contact running" "$(jp pod api-contact -n project-swan -o jsonpath='{.status.phase}')" "Running"
check "Pod uses SA secret-reader" "$(jp pod api-contact -n project-swan -o jsonpath='{.spec.serviceAccountName}')" "secret-reader"
check "Pod image" "$(jp pod api-contact -n project-swan -o jsonpath='{.spec.containers[0].image}')" "nginx:1-alpine"

if [ -s /opt/course/6/result.json ] && grep -q '"kind": *"SecretList"' /opt/course/6/result.json \
   && grep -q 'swan-credentials' /opt/course/6/result.json; then
  ok "/opt/course/6/result.json holds a SecretList incl. swan-credentials"
else
  bad "/opt/course/6/result.json missing, not a SecretList, or lacks the namespace secrets"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q6..."
kubectl delete namespace project-swan --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/6 || true
rm -f /tmp/.mock-q06-setup || true
echo "✅ Q6 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
