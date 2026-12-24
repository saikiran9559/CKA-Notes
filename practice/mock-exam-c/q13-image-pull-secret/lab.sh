#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q13-image-pull-secret - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q13: private registry wiring..."

kubectl create namespace project-registry --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy private-app -n project-registry --ignore-not-found 2>/dev/null || true
kubectl delete secret regcred -n project-registry --ignore-not-found 2>/dev/null || true
kubectl -n project-registry patch sa default --type json \
  -p '[{"op":"remove","path":"/imagePullSecrets"}]' 2>/dev/null || true

touch /tmp/.mockc-q13-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q13 ==="

check "secret type dockerconfigjson" \
  "$(jp secret regcred -n project-registry -o jsonpath='{.type}')" "kubernetes.io/dockerconfigjson"

CFG=$(jp secret regcred -n project-registry -o jsonpath='{.data.\.dockerconfigjson}' | base64 -d 2>/dev/null)
echo "$CFG" | grep -q 'registry.example.com' \
  && ok "secret targets registry.example.com" || bad "secret lacks the registry server"
echo "$CFG" | grep -q '"username":"ci-bot"' \
  && ok "username ci-bot" || bad "username ci-bot not in the secret"
AUTH_WANT=$(printf 'ci-bot:S3cr3t-CI-2026' | base64)
echo "$CFG" | grep -q "$AUTH_WANT" \
  && ok "auth token matches user:password" || bad "auth token does not match the dictated password"

SA=$(jp sa default -n project-registry -o jsonpath='{.imagePullSecrets[*].name}')
case " $SA " in
  *" regcred "*) ok "default SA carries imagePullSecret regcred" ;;
  *) bad "default SA imagePullSecrets (got: '${SA:-<none>}')" ;;
esac

# template must NOT set it; the live pod MUST have inherited it
TPL=$(jp deploy private-app -n project-registry -o jsonpath='{.spec.template.spec.imagePullSecrets[*].name}')
[ -z "$TPL" ] && ok "deployment template has no imagePullSecrets (inheritance tested)" \
              || bad "imagePullSecrets set in the template; the task wanted SA inheritance"

PODSEC=$(kubectl get pods -n project-registry -l app=private-app \
  -o jsonpath='{.items[0].spec.imagePullSecrets[*].name}' 2>/dev/null)
case " $PODSEC " in
  *" regcred "*) ok "live pod inherited regcred from the SA" ;;
  *) bad "live pod did not inherit regcred (got: '${PODSEC:-<none>}'); recreate the pod after patching the SA" ;;
esac

check "image as dictated" \
  "$(jp deploy private-app -n project-registry -o jsonpath='{.spec.template.spec.containers[0].image}')" \
  "registry.example.com/team/app:1.0"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q13..."
kubectl delete namespace project-registry --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockc-q13-setup || true
echo "✅ Q13 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
