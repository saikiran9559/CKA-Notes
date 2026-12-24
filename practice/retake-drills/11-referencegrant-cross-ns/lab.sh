#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/11-referencegrant-cross-ns - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GWAPI_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml"
NGF_VERSION="v1.6.2"
NGF_CRDS="https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/${NGF_VERSION}/deploy/crds.yaml"
NGF_DEPLOY="https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/${NGF_VERSION}/deploy/nodeport/deploy.yaml"
GW_NODEPORT=30080

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 11: cross-namespace backend..."

# Gateway API CRDs + a REAL controller (NGINX Gateway Fabric) so that
# RefNotPermitted and the resulting 500 are actually observable.
kubectl apply -f "$GWAPI_URL"
kubectl apply -f "$NGF_CRDS"
kubectl apply -f "$NGF_DEPLOY"
# pin the data-plane NodePort so curl targets are predictable, and
# switch externalTrafficPolicy to Cluster so the NodePort answers on
# EVERY node, not only the one running the NGF pod
kubectl patch svc nginx-gateway -n nginx-gateway --type=json \
  -p "[{\"op\":\"add\",\"path\":\"/spec/ports/0/nodePort\",\"value\":${GW_NODEPORT}},
      {\"op\":\"replace\",\"path\":\"/spec/externalTrafficPolicy\",\"value\":\"Cluster\"}]"
kubectl rollout status -n nginx-gateway deploy/nginx-gateway --timeout=180s

for NS in shop payments; do
  kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
done
kubectl delete httproute checkout -n shop --ignore-not-found 2>/dev/null || true
kubectl delete referencegrant allow-shop-routes -n payments --ignore-not-found 2>/dev/null || true

# GatewayClass `nginx` is created by the NGF manifest above.
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main
  namespace: shop
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    hostname: "shop.example.com"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payments-api
  namespace: payments
spec:
  replicas: 1
  selector:
    matchLabels: {app: payments-api}
  template:
    metadata:
      labels: {app: payments-api}
    spec:
      containers:
      - name: api
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: payments-api
  namespace: payments
spec:
  selector: {app: payments-api}
  ports: [{port: 80, targetPort: 80}]
EOF

kubectl rollout status -n payments deploy/payments-api --timeout=120s
kubectl get crd referencegrants.gateway.networking.k8s.io >/dev/null

touch /tmp/.retake-r11-setup
echo ""
echo "✅ Environment ready. Start your timer!"
echo "   Test through the gateway with:"
echo "   curl -s -o /dev/null -w '%{http_code}\\n' -H 'Host: shop.example.com' http://localhost:${GW_NODEPORT}/pay"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 11 ==="

R="httproute checkout -n shop"
check "parentRef main" "$(jp $R -o jsonpath='{.spec.parentRefs[0].name}')" "main"
jp $R -o jsonpath='{.spec.hostnames[*]}' | grep -q 'shop.example.com' \
  && ok "hostname shop.example.com" || bad "hostname missing"
check "path /pay" "$(jp $R -o jsonpath='{.spec.rules[0].matches[0].path.value}')" "/pay"
check "backend payments-api:80" "$(jp $R -o jsonpath='{.spec.rules[0].backendRefs[0].name}:{.spec.rules[0].backendRefs[0].port}')" "payments-api:80"
check "backendRef namespace: payments" "$(jp $R -o jsonpath='{.spec.rules[0].backendRefs[0].namespace}')" "payments"

G="referencegrant allow-shop-routes -n payments"
check "grant from HTTPRoute in shop" "$(jp $G -o jsonpath='{.spec.from[0].kind}/{.spec.from[0].namespace}')" "HTTPRoute/shop"
FG=$(jp $G -o jsonpath='{.spec.from[0].group}')
check "from group gateway.networking.k8s.io" "$FG" "gateway.networking.k8s.io"
check "grant to Service" "$(jp $G -o jsonpath='{.spec.to[0].kind}')" "Service"

kubectl get svc payments-api -n payments >/dev/null 2>&1 \
  && ok "payments-api still lives in payments" \
  || bad "payments-api missing from payments; it must not be moved"
kubectl get svc payments-api -n shop >/dev/null 2>&1 \
  && bad "a payments-api copy exists in shop; cross-ns reference was the task" \
  || ok "no duplicated service in shop"

# Live behavior: the controller must have resolved the cross-ns ref
# (grant in place -> ResolvedRefs=True) and traffic must flow.
RR=""
for _ in 1 2 3 4 5 6; do
  RR=$(jp $R -o jsonpath='{.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}')
  [ "$RR" = "True" ] && break
  sleep 2
done
check "ResolvedRefs condition True (grant accepted)" "$RR" "True"

CODE=""
for _ in 1 2 3 4 5 6 7 8 9 10; do
  CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 \
    -H 'Host: shop.example.com' "http://localhost:${GW_NODEPORT}/pay" 2>/dev/null)
  [ "$CODE" = "200" ] && break
  sleep 2
done
check "curl /pay through the gateway returns 200" "$CODE" "200"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 11..."
kubectl delete namespace shop payments --ignore-not-found 2>/dev/null || true
kubectl delete -f "$NGF_DEPLOY" --ignore-not-found 2>/dev/null \
  || kubectl delete namespace nginx-gateway --ignore-not-found 2>/dev/null || true
kubectl delete gatewayclass nginx --ignore-not-found 2>/dev/null || true
kubectl delete -f "$NGF_CRDS" --ignore-not-found 2>/dev/null || true
rm -f /tmp/.retake-r11-setup || true
echo "✅ Drill 11 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
