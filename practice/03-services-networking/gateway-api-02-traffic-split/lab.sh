#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# gateway-api/02-traffic-split - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: CRDs, class, Gateway, and the two app versions.
# Writing the weighted HTTPRoute is the exercise.
set -euo pipefail

echo "🔧 Setting up gateway-api scenario 02..."

kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.3.0/standard-install.yaml >/dev/null
kubectl wait --for=condition=Established crd/httproutes.gateway.networking.k8s.io --timeout=60s >/dev/null
echo "   Gateway API CRDs installed (v1.3.0)"

kubectl delete namespace canary --ignore-not-found 2>/dev/null || true
while kubectl get ns canary >/dev/null 2>&1; do sleep 2; done
kubectl create namespace canary

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: shop-class
spec:
  controllerName: example.com/shop-gateway-controller
---
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: shop-gw
  namespace: canary
spec:
  gatewayClassName: shop-class
  listeners:
  - name: http
    protocol: HTTP
    port: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop-v1
  namespace: canary
spec:
  replicas: 1
  selector:
    matchLabels: {app: shop, version: v1}
  template:
    metadata:
      labels: {app: shop, version: v1}
    spec:
      containers:
      - {name: app, image: nginx:1.27, ports: [{containerPort: 80}]}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop-v2
  namespace: canary
spec:
  replicas: 1
  selector:
    matchLabels: {app: shop, version: v2}
  template:
    metadata:
      labels: {app: shop, version: v2}
    spec:
      containers:
      - {name: app, image: nginx:1.27, ports: [{containerPort: 80}]}
---
apiVersion: v1
kind: Service
metadata:
  name: shop-v1
  namespace: canary
spec:
  selector: {app: shop, version: v1}
  ports: [{port: 80}]
---
apiVersion: v1
kind: Service
metadata:
  name: shop-v2
  namespace: canary
spec:
  selector: {app: shop, version: v2}
  ports: [{port: 80}]
EOF

kubectl rollout status deploy/shop-v1 -n canary --timeout=120s
kubectl rollout status deploy/shop-v2 -n canary --timeout=120s

echo ""
echo "📋 Given: Gateway shop-gw, Services shop-v1 and shop-v2 in canary"
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying gateway-api scenario 02 ==="

check "shop-route attached to shop-gw" \
  "$(jp httproute shop-route -n canary -o jsonpath='{.spec.parentRefs[0].name}')" "shop-gw"

RULES=$(jp httproute shop-route -n canary -o jsonpath='{.spec.rules[*].matches[0].path.value}' | wc -w | tr -d ' ')
check "exactly one rule (a split is ONE rule, two backends)" "$RULES" "1"

check "match PathPrefix /shop" \
  "$(jp httproute shop-route -n canary -o jsonpath='{.spec.rules[0].matches[0].path.type}/{.spec.rules[0].matches[0].path.value}')" "PathPrefix//shop"

# the two weighted backends, order-independent
B0=$(jp httproute shop-route -n canary -o jsonpath='{.spec.rules[0].backendRefs[0].name}:{.spec.rules[0].backendRefs[0].weight}')
B1=$(jp httproute shop-route -n canary -o jsonpath='{.spec.rules[0].backendRefs[1].name}:{.spec.rules[0].backendRefs[1].weight}')
PAIR=$(printf '%s\n%s' "$B0" "$B1" | sort | tr '\n' ' ' | sed 's/ $//')
check "backends shop-v1:90 and shop-v2:10 in one rule" "$PAIR" "shop-v1:90 shop-v2:10"

P0=$(jp httproute shop-route -n canary -o jsonpath='{.spec.rules[0].backendRefs[0].port}')
P1=$(jp httproute shop-route -n canary -o jsonpath='{.spec.rules[0].backendRefs[1].port}')
[ "$P0" = "80" ] && [ "$P1" = "80" ] && ok "both backendRefs on port 80" \
  || bad "backendRef ports wrong (got $P0 and $P1, want 80 and 80)"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup (CRDs stay; remove by hand if truly done:
# kubectl delete -f .../v1.3.0/standard-install.yaml)
set -u
echo "🧹 Cleaning up gateway-api scenario 02..."
kubectl delete httproute shop-route -n canary 2>/dev/null || true
kubectl delete gateway shop-gw -n canary 2>/dev/null || true
kubectl delete gatewayclass shop-class 2>/dev/null || true
kubectl delete namespace canary --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
