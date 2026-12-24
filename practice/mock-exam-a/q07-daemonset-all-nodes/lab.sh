#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q07-daemonset-all-nodes - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q7: DaemonSet on all nodes..."

kubectl create namespace project-tiger --dry-run=client -o yaml | kubectl apply -f -
kubectl delete ds ds-important -n project-tiger --ignore-not-found 2>/dev/null || true

touch /tmp/.mock-q07-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q7 ==="

check "DS image httpd:2-alpine" "$(jp ds ds-important -n project-tiger -o jsonpath='{.spec.template.spec.containers[0].image}')" "httpd:2-alpine"

check "DS label id" "$(jp ds ds-important -n project-tiger -o jsonpath='{.metadata.labels.id}')" "ds-important"
check "DS label uuid" "$(jp ds ds-important -n project-tiger -o jsonpath='{.metadata.labels.uuid}')" "18426a0b-5f59-4e10-923f-c0e078e82462"
check "Pod template label id" "$(jp ds ds-important -n project-tiger -o jsonpath='{.spec.template.metadata.labels.id}')" "ds-important"
check "Pod template label uuid" "$(jp ds ds-important -n project-tiger -o jsonpath='{.spec.template.metadata.labels.uuid}')" "18426a0b-5f59-4e10-923f-c0e078e82462"

check "cpu request 10m" "$(jp ds ds-important -n project-tiger -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')" "10m"
check "memory request 10Mi" "$(jp ds ds-important -n project-tiger -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory}')" "10Mi"

NODES=$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')
check "one ready Pod per node ($NODES nodes)" "$(jp ds ds-important -n project-tiger -o jsonpath='{.status.numberReady}')" "$NODES"

CP=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
ON=$(kubectl get pods -n project-tiger -l id=ds-important -o jsonpath='{.items[*].spec.nodeName}' 2>/dev/null)
case " $ON " in
  *" $CP "*) ok "a Pod runs on the controlplane ($CP)" ;;
  *) bad "no Pod on controlplane $CP (pods on: '${ON:-<none>}')" ;;
esac

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q7..."
kubectl delete ds ds-important -n project-tiger --ignore-not-found 2>/dev/null || true
# namespace project-tiger is shared with Q8; only drop it if Q8 is not active
if ! kubectl get deploy deploy-important -n project-tiger >/dev/null 2>&1; then
  kubectl delete namespace project-tiger --ignore-not-found 2>/dev/null || true
fi
rm -f /tmp/.mock-q07-setup || true
echo "✅ Q7 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
