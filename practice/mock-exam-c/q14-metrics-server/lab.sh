#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q14-metrics-server - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q14: metrics-server..."

# rerun = reset: remove any prior install so the student starts clean
kubectl delete -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml \
  --ignore-not-found >/dev/null 2>&1 || true
mkdir -p /opt/course/14
rm -f /opt/course/14/top-nodes.txt /opt/course/14/top-pods.txt

# prove the starting state: top must fail
if kubectl top node >/dev/null 2>&1; then
  echo "❌ ERROR: kubectl top already works; metrics-server still installed. Rerun setup in ~30s."
  exit 1
fi

touch /tmp/.mockc-q14-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q14 ==="

ARGS=$(kubectl -n kube-system get deploy metrics-server \
  -o jsonpath='{.spec.template.spec.containers[0].args[*]}' 2>/dev/null)
case "$ARGS" in
  *kubelet-insecure-tls*) ok "--kubelet-insecure-tls set" ;;
  *) bad "--kubelet-insecure-tls missing from the metrics-server args" ;;
esac

READY=$(kubectl -n kube-system get deploy metrics-server -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
[ "${READY:-0}" -ge 1 ] && ok "metrics-server Deployment ready" \
                        || bad "metrics-server Deployment not ready"

AVAIL=$(kubectl get apiservice v1beta1.metrics.k8s.io \
  -o jsonpath='{.status.conditions[?(@.type=="Available")].status}' 2>/dev/null)
[ "$AVAIL" = "True" ] && ok "APIService v1beta1.metrics.k8s.io Available" \
                      || bad "APIService not Available (got: '${AVAIL:-absent}')"

kubectl top node >/dev/null 2>&1 && ok "kubectl top node works live" \
                                 || bad "kubectl top node still fails"

F=/opt/course/14/top-nodes.txt
if [ -s "$F" ] && grep -q 'CPU' "$F" && grep -q "$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')" "$F"; then
  ok "top-nodes.txt holds kubectl top node output"
else
  bad "top-nodes.txt missing or not top-node output"
fi

F=/opt/course/14/top-pods.txt
N=$(sed '/^$/d' "$F" 2>/dev/null | wc -l | tr -d ' ')
if [ "$N" = "2" ]; then
  OK2=1
  while read -r P; do
    kubectl -n kube-system get pod "$P" >/dev/null 2>&1 || OK2=0
  done < <(sed '/^$/d' "$F")
  [ "$OK2" = "1" ] && ok "top-pods.txt lists 2 existing kube-system pods" \
                   || bad "top-pods.txt entries are not kube-system pod names"
else
  bad "top-pods.txt must hold exactly 2 pod names (got $N lines)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q14..."
kubectl delete -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml \
  --ignore-not-found >/dev/null 2>&1 || true
rm -rf /opt/course/14 || true
rm -f /tmp/.mockc-q14-setup || true
echo "✅ Q14 cleaned up (metrics-server removed)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
