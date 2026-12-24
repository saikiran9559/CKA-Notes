#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# gateway-api/01-gateway-and-route - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: installs Gateway API CRDs (standard channel,
# pinned), a GatewayClass, and the app behind it. Building the
# Gateway and HTTPRoute is the exercise.
set -euo pipefail

echo "🔧 Setting up gateway-api scenario 01..."

# CRDs (idempotent apply; pinned release so drills stay stable)
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.3.0/standard-install.yaml >/dev/null
kubectl wait --for=condition=Established crd/gateways.gateway.networking.k8s.io --timeout=60s >/dev/null
kubectl wait --for=condition=Established crd/httproutes.gateway.networking.k8s.io --timeout=60s >/dev/null
echo "   Gateway API CRDs installed (v1.3.0)"

# reset previous attempts
kubectl delete httproute web-route -n gw-demo --ignore-not-found 2>/dev/null || true
kubectl delete gateway main-gw -n gw-demo --ignore-not-found 2>/dev/null || true
kubectl delete namespace gw-demo --ignore-not-found 2>/dev/null || true
while kubectl get ns gw-demo >/dev/null 2>&1; do sleep 2; done
kubectl create namespace gw-demo

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: nginx-class
spec:
  controllerName: example.com/nginx-gateway-controller
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: gw-demo
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports: [{containerPort: 80}]
---
apiVersion: v1
kind: Service
metadata:
  name: web-svc
  namespace: gw-demo
spec:
  selector: {app: web}
  ports: [{port: 80, targetPort: 80}]
EOF

kubectl rollout status deploy/web -n gw-demo --timeout=120s

echo ""
echo "📋 Given: GatewayClass nginx-class, deploy web + svc web-svc in gw-demo"
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying gateway-api scenario 01 ==="

check "Gateway main-gw uses nginx-class" \
  "$(jp gateway main-gw -n gw-demo -o jsonpath='{.spec.gatewayClassName}')" "nginx-class"
check "listener name http" \
  "$(jp gateway main-gw -n gw-demo -o jsonpath='{.spec.listeners[0].name}')" "http"
check "listener protocol HTTP" \
  "$(jp gateway main-gw -n gw-demo -o jsonpath='{.spec.listeners[0].protocol}')" "HTTP"
check "listener port 80" \
  "$(jp gateway main-gw -n gw-demo -o jsonpath='{.spec.listeners[0].port}')" "80"

check "HTTPRoute parentRef is main-gw" \
  "$(jp httproute web-route -n gw-demo -o jsonpath='{.spec.parentRefs[0].name}')" "main-gw"
check "hostname www.example.com" \
  "$(jp httproute web-route -n gw-demo -o jsonpath='{.spec.hostnames[0]}')" "www.example.com"
check "match PathPrefix /" \
  "$(jp httproute web-route -n gw-demo -o jsonpath='{.spec.rules[0].matches[0].path.type}/{.spec.rules[0].matches[0].path.value}')" "PathPrefix//"
check "backend web-svc" \
  "$(jp httproute web-route -n gw-demo -o jsonpath='{.spec.rules[0].backendRefs[0].name}')" "web-svc"
check "backend port 80" \
  "$(jp httproute web-route -n gw-demo -o jsonpath='{.spec.rules[0].backendRefs[0].port}')" "80"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup (leaves the CRDs installed; other scenarios use them)
set -u
echo "🧹 Cleaning up gateway-api scenario 01..."
kubectl delete httproute web-route -n gw-demo 2>/dev/null || true
kubectl delete gateway main-gw -n gw-demo 2>/dev/null || true
kubectl delete gatewayclass nginx-class 2>/dev/null || true
kubectl delete namespace gw-demo --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
