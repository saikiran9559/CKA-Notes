#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q05-httproute-canary - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GWAPI_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q5: HTTPRoute canary..."

kubectl apply -f "$GWAPI_URL"
kubectl create namespace project-neptune --dry-run=client -o yaml | kubectl apply -f -
kubectl delete httproute web-canary -n project-neptune --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/5
rm -f /opt/course/5/rollback.yaml

for V in v1 v2; do
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-${V}
  namespace: project-neptune
spec:
  replicas: 1
  selector: {matchLabels: {app: web-${V}}}
  template:
    metadata: {labels: {app: web-${V}}}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: web-${V}
  namespace: project-neptune
spec:
  selector: {app: web-${V}}
  ports: [{port: 80, targetPort: 80}]
EOF
done

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: nginx
spec:
  controllerName: example.com/nginx-gateway-controller
---
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main
  namespace: project-neptune
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    hostname: "web.neptune.example.com"
EOF

kubectl get gateway main -n project-neptune >/dev/null

touch /tmp/.mockb-q05-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q5 ==="

R="httproute web-canary -n project-neptune"
if ! kubectl get $R >/dev/null 2>&1; then
  bad "HTTPRoute web-canary not found"
else
  ok "HTTPRoute web-canary exists"
  kubectl get $R -o jsonpath='{.spec.parentRefs[*].name}' 2>/dev/null | grep -qw main \
    && ok "attached to Gateway main" || bad "parentRefs does not reference main"
  kubectl get $R -o jsonpath='{.spec.hostnames[*]}' 2>/dev/null | grep -q 'web.neptune.example.com' \
    && ok "hostname web.neptune.example.com" || bad "hostname missing"

  NRULES=$(kubectl get $R -o jsonpath='{.spec.rules[*]}' 2>/dev/null | grep -o 'backendRefs' | wc -l | tr -d ' ')
  W1=$(kubectl get $R -o jsonpath='{.spec.rules[0].backendRefs[?(@.name=="web-v1")].weight}' 2>/dev/null)
  W2=$(kubectl get $R -o jsonpath='{.spec.rules[0].backendRefs[?(@.name=="web-v2")].weight}' 2>/dev/null)
  if [ -n "$W1" ] && [ -n "$W2" ] && [ "$W2" -gt 0 ] && [ $((W1 * 1)) -eq $((W2 * 4)) ]; then
    ok "weights in 80/20 proportion in one rule ($W1/$W2)"
  else
    bad "weights not 4:1 in rule 0 (web-v1: '${W1:-unset}', web-v2: '${W2:-unset}')"
  fi
fi

F=/opt/course/5/rollback.yaml
if [ -s "$F" ]; then
  # must keep both backends, v2 with weight 0
  if grep -q 'web-v2' "$F" && grep -q 'web-v1' "$F" \
     && grep -B3 -A3 'web-v2' "$F" | grep -Eq 'weight: *0 *$' ; then
    ok "rollback.yaml keeps both backends, web-v2 at weight 0"
  else
    bad "rollback.yaml does not show web-v2 with weight 0 alongside web-v1"
  fi
  if kubectl get httproute web-canary -n project-neptune \
      -o jsonpath='{.spec.rules[0].backendRefs[?(@.name=="web-v2")].weight}' 2>/dev/null | grep -q '^0$'; then
    bad "rollback.yaml was APPLIED; the task said do not apply it"
  else
    ok "rollback not applied to the cluster"
  fi
else
  bad "/opt/course/5/rollback.yaml missing or empty"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q5..."
kubectl delete namespace project-neptune --ignore-not-found 2>/dev/null || true
kubectl delete gatewayclass nginx --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/5 || true
rm -f /tmp/.mockb-q05-setup || true
echo "✅ Q5 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
