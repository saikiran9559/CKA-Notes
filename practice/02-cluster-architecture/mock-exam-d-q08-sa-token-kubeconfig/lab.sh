#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q08-sa-token-kubeconfig - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q8: SA token kubeconfig..."

kubectl create namespace project-ci --dry-run=client -o yaml | kubectl apply -f -
kubectl delete rolebinding ci-bot-view -n project-ci --ignore-not-found 2>/dev/null || true
kubectl delete sa ci-bot -n project-ci --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/8
rm -f /opt/course/8/ci-bot.kubeconfig

# something to list
kubectl -n project-ci create deployment ci-runner --image=nginx:1-alpine --replicas=1 \
  --dry-run=client -o yaml | kubectl apply -f -

touch /tmp/.mockd-q08-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q8 ==="

kubectl get sa ci-bot -n project-ci >/dev/null 2>&1 \
  && ok "ServiceAccount ci-bot exists" || bad "ServiceAccount ci-bot missing"

check "RoleBinding references ClusterRole view" \
  "$(jp rolebinding ci-bot-view -n project-ci -o jsonpath='{.roleRef.kind}/{.roleRef.name}')" "ClusterRole/view"
check "RoleBinding subject" \
  "$(jp rolebinding ci-bot-view -n project-ci -o jsonpath='{.subjects[0].kind}/{.subjects[0].namespace}/{.subjects[0].name}')" "ServiceAccount/project-ci/ci-bot"

KC=/opt/course/8/ci-bot.kubeconfig
if [ -s "$KC" ]; then
  WHO=$(kubectl --kubeconfig "$KC" auth whoami -o jsonpath='{.status.userInfo.username}' 2>/dev/null)
  check "kubeconfig authenticates as the SA" "$WHO" "system:serviceaccount:project-ci:ci-bot"
  grep -q 'token:' "$KC" \
    && ok "kubeconfig uses token auth" \
    || bad "kubeconfig does not carry a token credential"
  kubectl --kubeconfig "$KC" get pods -n project-ci >/dev/null 2>&1 \
    && ok "can list pods in project-ci" || bad "cannot list pods in project-ci"
  [ "$(kubectl --kubeconfig "$KC" auth can-i create pods -n project-ci 2>/dev/null)" = "no" ] \
    && ok "cannot create pods (view is read-only)" || bad "can create pods; grant too wide"
  [ "$(kubectl --kubeconfig "$KC" auth can-i get pods -n default 2>/dev/null)" = "no" ] \
    && ok "no access outside project-ci" || bad "SA can read other namespaces; used a ClusterRoleBinding?"
else
  bad "$KC missing or empty"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q8..."
kubectl delete namespace project-ci --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/8 || true
rm -f /tmp/.mockd-q08-setup || true
echo "✅ Q8 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
