#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/09-group-rbac-impersonation - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 9: group RBAC..."

kubectl create namespace project-dev --dry-run=client -o yaml | kubectl apply -f -
kubectl delete rolebinding app-team-edit -n project-dev --ignore-not-found 2>/dev/null || true
kubectl delete clusterrolebinding app-team-view --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/r9
rm -f /opt/course/r9/checks.sh

# prove the starting state: group has no access
if [ "$(kubectl auth can-i list pods -n project-dev --as=probe --as-group=app-team 2>/dev/null)" = "yes" ]; then
  echo "❌ ERROR: group already has access; cleanup first."
  exit 1
fi

touch /tmp/.retake-r9-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 9 ==="

check "RoleBinding roleRef" "$(jp rolebinding app-team-edit -n project-dev -o jsonpath='{.roleRef.kind}/{.roleRef.name}')" "ClusterRole/edit"
check "RoleBinding subject Group app-team" "$(jp rolebinding app-team-edit -n project-dev -o jsonpath='{.subjects[0].kind}/{.subjects[0].name}')" "Group/app-team"
check "CRB roleRef" "$(jp clusterrolebinding app-team-view -o jsonpath='{.roleRef.kind}/{.roleRef.name}')" "ClusterRole/view"
check "CRB subject Group app-team" "$(jp clusterrolebinding app-team-view -o jsonpath='{.subjects[0].kind}/{.subjects[0].name}')" "Group/app-team"

CANI(){ kubectl auth can-i "$@" --as=probe --as-group=app-team 2>/dev/null; }
check "group CAN create deployments in project-dev" "$(CANI create deployments -n project-dev)" "yes"
check "group CAN list pods in kube-system" "$(CANI list pods -n kube-system)" "yes"
check "group canNOT delete pods in kube-system" "$(CANI delete pods -n kube-system)" "no"
check "group canNOT read secrets in kube-system" "$(CANI get secrets -n kube-system)" "no"

F=/opt/course/r9/checks.sh
if [ -s "$F" ] && grep -q -- '--as-group=app-team' "$F" && grep -q 'auth can-i' "$F" \
   && [ "$(grep -c 'can-i' "$F")" -ge 4 ]; then
  ok "checks.sh holds the four impersonation commands"
else
  bad "checks.sh missing or lacks four 'auth can-i ... --as-group=app-team' commands"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 9..."
kubectl delete rolebinding app-team-edit -n project-dev --ignore-not-found 2>/dev/null || true
kubectl delete clusterrolebinding app-team-view --ignore-not-found 2>/dev/null || true
kubectl delete namespace project-dev --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/r9 || true
rm -f /tmp/.retake-r9-setup || true
echo "✅ Drill 9 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
