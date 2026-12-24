#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q10-static-pod-service - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q10: static pod + NodePort..."

# clean reruns
rm -f /etc/kubernetes/manifests/my-static-pod.yaml 2>/dev/null || true
kubectl delete svc static-pod-service --ignore-not-found 2>/dev/null || true
sleep 2

touch /tmp/.mock-q10-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q10 ==="

CP=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
POD="my-static-pod-${CP}"

check "static pod $POD running" "$(jp pod "$POD" -o jsonpath='{.status.phase}')" "Running"
check "image nginx:1-alpine" "$(jp pod "$POD" -o jsonpath='{.spec.containers[0].image}')" "nginx:1-alpine"
check "cpu request 10m" "$(jp pod "$POD" -o jsonpath='{.spec.containers[0].resources.requests.cpu}')" "10m"
check "memory request 20Mi" "$(jp pod "$POD" -o jsonpath='{.spec.containers[0].resources.requests.memory}')" "20Mi"

# truly static: owned by the Node, and the manifest file exists
OWNER=$(jp pod "$POD" -o jsonpath='{.metadata.ownerReferences[0].kind}')
check "pod is kubelet-managed (owner Node)" "$OWNER" "Node"
[ -f /etc/kubernetes/manifests/my-static-pod.yaml ] \
  && ok "manifest file in /etc/kubernetes/manifests/" \
  || bad "no my-static-pod.yaml in /etc/kubernetes/manifests/"

check "service type NodePort" "$(jp svc static-pod-service -o jsonpath='{.spec.type}')" "NodePort"
check "service port 80" "$(jp svc static-pod-service -o jsonpath='{.spec.ports[0].port}')" "80"

EP=$(kubectl get endpoints static-pod-service -o jsonpath='{.subsets[0].addresses[0].ip}' 2>/dev/null)
PODIP=$(jp pod "$POD" -o jsonpath='{.status.podIP}')
if [ -n "$EP" ] && [ "$EP" = "$PODIP" ]; then
  ok "service has the static pod as its endpoint"
else
  bad "service endpoint mismatch (endpoint: '${EP:-<none>}', pod IP: '${PODIP:-<none>}')"
fi

NP=$(jp svc static-pod-service -o jsonpath='{.spec.ports[0].nodePort}')
if [ -n "$NP" ] && curl -s -m 3 "localhost:${NP}" | grep -qi nginx; then
  ok "HTTP answer via NodePort $NP"
else
  bad "no HTTP answer via NodePort '${NP:-<none>}'"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q10..."
rm -f /etc/kubernetes/manifests/my-static-pod.yaml 2>/dev/null || true
kubectl delete svc static-pod-service --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mock-q10-setup || true
echo "✅ Q10 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
