#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q06-nodeport-local-traffic - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q6: externalTrafficPolicy Local..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi
if ! kubectl -n kube-system get ds kube-proxy >/dev/null 2>&1; then
  echo "❌ This cluster runs without kube-proxy; NodePort semantics differ. SKIP Q6."
  exit 1
fi

kubectl create namespace project-edge --dry-run=client -o yaml | kubectl apply -f -
kubectl delete svc echo-np -n project-edge --ignore-not-found 2>/dev/null || true
kubectl delete deploy echo -n project-edge --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/6
rm -f /opt/course/6/serving-node.txt

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: echo
  namespace: project-edge
spec:
  replicas: 1
  selector:
    matchLabels: {app: echo}
  template:
    metadata:
      labels: {app: echo}
    spec:
      nodeSelector:
        kubernetes.io/hostname: node01
      containers:
      - name: echo
        image: nginx:1-alpine
EOF

kubectl rollout status -n project-edge deploy/echo --timeout=120s

touch /tmp/.mockd-q06-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q6 ==="

S="svc echo-np -n project-edge"
check "type NodePort" "$(jp $S -o jsonpath='{.spec.type}')" "NodePort"
check "port 80" "$(jp $S -o jsonpath='{.spec.ports[0].port}')" "80"
check "nodePort 30080" "$(jp $S -o jsonpath='{.spec.ports[0].nodePort}')" "30080"
check "externalTrafficPolicy Local" "$(jp $S -o jsonpath='{.spec.externalTrafficPolicy}')" "Local"

EP=$(kubectl get endpoints echo-np -n project-edge -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
[ "$EP" -ge 1 ] && ok "service has endpoints" || bad "service has no endpoints (selector?)"

if curl -s -m 3 localhost:30080 >/dev/null 2>&1; then
  bad "controlplane:30080 answers; with Local it must NOT (no local endpoint here)"
else
  ok "controlplane:30080 does not answer (Local semantics)"
fi
if $SSH 'curl -s -m 3 localhost:30080' 2>/dev/null | grep -qi nginx; then
  ok "node01:30080 answers"
else
  bad "node01:30080 does not answer"
fi

GOT=$(tr -d '[:space:]' < /opt/course/6/serving-node.txt 2>/dev/null)
check "serving-node.txt" "$GOT" "node01"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q6..."
kubectl delete namespace project-edge --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/6 || true
rm -f /tmp/.mockd-q06-setup || true
echo "✅ Q6 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
