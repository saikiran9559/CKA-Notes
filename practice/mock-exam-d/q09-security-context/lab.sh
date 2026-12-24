#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q09-security-context - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q9: securityContext..."

kubectl create namespace project-sec --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod secure-runner -n project-sec --ignore-not-found --force --grace-period=0 2>/dev/null || true

touch /tmp/.mockd-q09-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q9 ==="

P="pod secure-runner -n project-sec"
check "pod Running" "$(jp $P -o jsonpath='{.status.phase}')" "Running"
check "runAsUser 1000" "$(jp $P -o jsonpath='{.spec.securityContext.runAsUser}')" "1000"
check "runAsGroup 3000" "$(jp $P -o jsonpath='{.spec.securityContext.runAsGroup}')" "3000"
check "fsGroup 2000" "$(jp $P -o jsonpath='{.spec.securityContext.fsGroup}')" "2000"
check "allowPrivilegeEscalation false" "$(jp $P -o jsonpath='{.spec.containers[0].securityContext.allowPrivilegeEscalation}')" "false"
check "readOnlyRootFilesystem true" "$(jp $P -o jsonpath='{.spec.containers[0].securityContext.readOnlyRootFilesystem}')" "true"

M=$(jp $P -o jsonpath='{.spec.containers[0].volumeMounts[?(@.name=="work")].mountPath}')
check "emptyDir work mounted at /data" "$M" "/data"

IDOUT=$(kubectl -n project-sec exec secure-runner -- id 2>/dev/null)
echo "$IDOUT" | grep -q 'uid=1000' && ok "runs as uid 1000" || bad "id does not show uid=1000 ($IDOUT)"
echo "$IDOUT" | grep -q 'gid=3000' && ok "primary gid 3000" || bad "id does not show gid=3000"
echo "$IDOUT" | grep -q '2000' && ok "supplementary group 2000 (fsGroup)" || bad "group 2000 missing from id"

kubectl -n project-sec exec secure-runner -- sh -c 'touch /data/verify-ok' >/dev/null 2>&1 \
  && ok "/data is writable" || bad "/data is not writable"
if kubectl -n project-sec exec secure-runner -- sh -c 'touch /tmp/verify-x' >/dev/null 2>&1; then
  bad "/tmp is writable; root filesystem is not read-only"
else
  ok "root filesystem is read-only"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q9..."
kubectl delete namespace project-sec --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockd-q09-setup || true
echo "✅ Q9 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
