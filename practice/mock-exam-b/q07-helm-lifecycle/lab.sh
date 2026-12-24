#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q07-helm-lifecycle - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q7: Helm lifecycle..."

if ! command -v helm >/dev/null 2>&1; then
  echo "❌ ERROR: helm not installed on this playground."
  echo "   Install it first: curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash"
  exit 1
fi

kubectl create namespace project-helm --dry-run=client -o yaml | kubectl apply -f -
helm -n project-helm uninstall web-podinfo 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true
mkdir -p /opt/course/7
rm -f /opt/course/7/history.txt

touch /tmp/.mockb-q07-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Q7 ==="

STATUS=$(helm -n project-helm list -f '^web-podinfo$' -o json 2>/dev/null)
if [ -z "$STATUS" ] || [ "$STATUS" = "[]" ]; then
  bad "release web-podinfo not found in project-helm"
else
  ok "release web-podinfo exists"
  echo "$STATUS" | grep -q '"status":"deployed"' \
    && ok "release status deployed" || bad "release not in deployed state"
  echo "$STATUS" | grep -q '"chart":"podinfo-6.7.0"' \
    && ok "current chart is podinfo-6.7.0 (rolled back)" \
    || bad "current chart is not podinfo-6.7.0 (got: $(echo "$STATUS" | grep -o '"chart":"[^"]*"'))"
fi

REVS=$(helm -n project-helm history web-podinfo 2>/dev/null | tail -n +2 | wc -l | tr -d ' ')
[ "${REVS:-0}" -ge 3 ] && ok "history has >= 3 revisions ($REVS)" \
                       || bad "history has only '${REVS:-0}' revisions; expected install+upgrade+rollback"

VAL=$(helm -n project-helm get values web-podinfo -o json 2>/dev/null | grep -o '"replicaCount":2')
[ -n "$VAL" ] && ok "replicaCount=2 still set on the release" \
              || bad "replicaCount=2 not among release values"

# resolve the deployment name through helm itself; chart fullname
# helpers vary (podinfo collapses <release>-<chart> when the release
# name already contains "podinfo")
DNAME=$(helm -n project-helm get manifest web-podinfo 2>/dev/null \
  | awk '/^kind: Deployment$/{f=1} f && /^  name:/{print $2; exit}')
READY=$(kubectl -n project-helm get deploy "${DNAME:-web-podinfo}" -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
check "2 ready replicas in the cluster (deploy ${DNAME:-web-podinfo})" "$READY" "2"

if [ -s /opt/course/7/history.txt ] && grep -q 'REVISION\|Rollback\|superseded' /opt/course/7/history.txt; then
  ok "/opt/course/7/history.txt holds helm history output"
else
  bad "/opt/course/7/history.txt missing or not helm history output"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q7..."
helm -n project-helm uninstall web-podinfo 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true
kubectl delete namespace project-helm --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/7 || true
rm -f /tmp/.mockb-q07-setup || true
echo "✅ Q7 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
