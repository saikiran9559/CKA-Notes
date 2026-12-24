#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-2/04-aggregated-clusterrole - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 2-4: aggregated ClusterRole..."

kubectl delete clusterrole monitor-core monitor-nodes monitor-all --ignore-not-found 2>/dev/null || true
kubectl delete clusterrolebinding monitor-all-binding --ignore-not-found 2>/dev/null || true
rm -f /root/r2-4-cani.txt

kubectl get clusterrole monitor-all >/dev/null 2>&1 \
  && { echo "❌ ERROR: monitor-all still present; reset failed."; exit 1; }

touch /tmp/.r2-4-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 2-4 ==="

for R in monitor-core monitor-nodes; do
  L=$(kubectl get clusterrole "$R" -o jsonpath='{.metadata.labels.rbac\.example\.com/aggregate-to-monitor}' 2>/dev/null)
  check "$R labeled aggregate-to-monitor=true" "$L" "true"
done
kubectl get clusterrole monitor-core -o jsonpath='{.rules[*].resources}' 2>/dev/null | grep -q 'pods' \
  && kubectl get clusterrole monitor-core -o jsonpath='{.rules[*].resources}' 2>/dev/null | grep -q 'services' \
  && ok "monitor-core covers pods and services" \
  || bad "monitor-core rules missing pods/services"
kubectl get clusterrole monitor-nodes -o jsonpath='{.rules[*].resources}' 2>/dev/null | grep -q 'nodes' \
  && ok "monitor-nodes covers nodes" || bad "monitor-nodes rules missing nodes"

SEL=$(kubectl get clusterrole monitor-all -o jsonpath='{.aggregationRule.clusterRoleSelectors[0].matchLabels.rbac\.example\.com/aggregate-to-monitor}' 2>/dev/null)
check "monitor-all aggregationRule selects the label" "$SEL" "true"

# the controller must have assembled the union of child rules
FILLED=""
for _ in $(seq 1 10); do
  FILLED=$(kubectl get clusterrole monitor-all -o jsonpath='{.rules[*].resources}' 2>/dev/null)
  echo "$FILLED" | grep -q 'nodes' && echo "$FILLED" | grep -q 'pods' && break
  sleep 2
done
echo "$FILLED" | grep -q 'nodes' && echo "$FILLED" | grep -q 'pods' \
  && ok "controller filled monitor-all rules (pods + nodes present)" \
  || bad "monitor-all rules not aggregated (got: '${FILLED:-<none>}')"

SUBJ=$(kubectl get clusterrolebinding monitor-all-binding -o jsonpath='{.subjects[0].kind}/{.subjects[0].name}' 2>/dev/null)
check "binding subject Group/monitoring" "$SUBJ" "Group/monitoring"
ROLE=$(kubectl get clusterrolebinding monitor-all-binding -o jsonpath='{.roleRef.name}' 2>/dev/null)
check "binding roleRef monitor-all" "$ROLE" "monitor-all"

check "group can list nodes" "$(kubectl auth can-i list nodes --as=jane --as-group=monitoring 2>/dev/null)" "yes"
check "group can list pods"  "$(kubectl auth can-i list pods -A --as=jane --as-group=monitoring 2>/dev/null)" "yes"
check "group can NOT delete pods" "$(kubectl auth can-i delete pods -A --as=jane --as-group=monitoring 2>/dev/null)" "no"

grep -q 'yes' /root/r2-4-cani.txt 2>/dev/null \
  && ok "evidence file holds the yes" \
  || bad "/root/r2-4-cani.txt missing or without yes"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 2-4..."
kubectl delete clusterrole monitor-core monitor-nodes monitor-all --ignore-not-found 2>/dev/null || true
kubectl delete clusterrolebinding monitor-all-binding --ignore-not-found 2>/dev/null || true
rm -f /root/r2-4-cani.txt /tmp/.r2-4-setup || true
echo "✅ Drill 2-4 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
