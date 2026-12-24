#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q04-taints-dedicated-node - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q4: dedicated node..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

# rerun = reset: strip label/taint, remove workloads
kubectl label node node01 team- 2>/dev/null || true
kubectl taint node node01 dedicated- 2>/dev/null || true
kubectl create namespace project-analytics --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy crunch -n project-analytics --ignore-not-found 2>/dev/null || true
kubectl delete pod bystander --ignore-not-found --force --grace-period=0 2>/dev/null || true

touch /tmp/.mockc-q04-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q4 ==="

check "node01 label team=analytics" "$(jp node node01 -o jsonpath='{.metadata.labels.team}')" "analytics"
TAINT=$(jp node node01 -o jsonpath='{range .spec.taints[?(@.key=="dedicated")]}{.key}={.value}:{.effect}{end}')
check "node01 taint" "$TAINT" "dedicated=analytics:NoSchedule"

D="deploy crunch -n project-analytics"
TOL=$(jp $D -o jsonpath='{range .spec.template.spec.tolerations[?(@.key=="dedicated")]}{.value}:{.effect}{end}')
check "crunch tolerates the taint" "$TOL" "analytics:NoSchedule"
check "crunch nodeSelector team=analytics" "$(jp $D -o jsonpath='{.spec.template.spec.nodeSelector.team}')" "analytics"
check "crunch 2 ready" "$(jp $D -o jsonpath='{.status.readyReplicas}')" "2"

ON=$(kubectl get pods -n project-analytics -l app=crunch \
  -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.spec.nodeName}{"\n"}{end}' 2>/dev/null | sort -u)
if [ -z "$ON" ]; then
  ON=$(kubectl get pods -n project-analytics \
    -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.spec.nodeName}{"\n"}{end}' 2>/dev/null | sort -u)
fi
check "both crunch pods on node01" "$ON" "node01"

check "bystander is Pending" "$(jp pod bystander -o jsonpath='{.status.phase}')" "Pending"
BN=$(jp pod bystander -o jsonpath='{.spec.nodeName}')
[ -z "$BN" ] && ok "bystander has no assigned node" || bad "bystander landed on '$BN'"
BT=$(jp pod bystander -o jsonpath='{.spec.tolerations[*].key}')
case "$BT" in
  *dedicated*|*control-plane*) bad "bystander has extra tolerations; it must be a plain pod" ;;
  *) ok "bystander is a plain pod (no extra tolerations)" ;;
esac

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q4..."
kubectl delete pod bystander --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete namespace project-analytics --ignore-not-found 2>/dev/null || true
kubectl taint node node01 dedicated- 2>/dev/null || true
kubectl label node node01 team- 2>/dev/null || true
rm -f /tmp/.mockc-q04-setup || true
echo "✅ Q4 cleaned up (taint and label removed from node01)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
