#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-2/06-gateway-allowedroutes - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GWAPI_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml"
NGF_VERSION="v1.6.2"
NGF_CRDS="https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/${NGF_VERSION}/deploy/crds.yaml"
NGF_DEPLOY="https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/${NGF_VERSION}/deploy/nodeport/deploy.yaml"
GW_NODEPORT=30080

gw_curl() {
  curl -s -o /dev/null -w '%{http_code}' --max-time 5 \
    -H 'Host: app.example.com' "http://localhost:${GW_NODEPORT}/" 2>/dev/null
}

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 2-6: unadopted route..."

kubectl apply -f "$GWAPI_URL"
kubectl apply -f "$NGF_CRDS"
kubectl apply -f "$NGF_DEPLOY"
kubectl patch svc nginx-gateway -n nginx-gateway --type=json \
  -p "[{\"op\":\"add\",\"path\":\"/spec/ports/0/nodePort\",\"value\":${GW_NODEPORT}},
      {\"op\":\"replace\",\"path\":\"/spec/externalTrafficPolicy\",\"value\":\"Cluster\"}]"
kubectl rollout status -n nginx-gateway deploy/nginx-gateway --timeout=180s

kubectl delete namespace infra web-app --ignore-not-found --wait=true 2>/dev/null || true
kubectl create namespace infra
kubectl create namespace web-app

# the restriction is the DEFAULT (from: Same) made explicit
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: shared
  namespace: infra
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    hostname: "app.example.com"
    allowedRoutes:
      namespaces:
        from: Same
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: web-app
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
      - name: web
        image: nginx:1.27-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: web-app
spec:
  selector: {app: web}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web
  namespace: web-app
spec:
  parentRefs:
  - name: shared
    namespace: infra
  hostnames:
  - "app.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: web
      port: 80
EOF
kubectl rollout status -n web-app deploy/web --timeout=120s

# prove the fault: route NOT accepted, gateway answers 404
ACC=""
for _ in $(seq 1 15); do
  ACC=$(kubectl get httproute web -n web-app \
    -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)
  [ -n "$ACC" ] && break
  sleep 2
done
[ "$ACC" = "False" ] || { echo "❌ ERROR: route unexpectedly accepted (got '$ACC'); setup failed."; exit 1; }
CODE=$(gw_curl)
[ "$CODE" = "404" ] || { echo "❌ ERROR: expected 404 pre-fix, got '$CODE'."; exit 1; }

touch /tmp/.r2-6-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 2-6 ==="

FROM=$(kubectl get gateway shared -n infra -o jsonpath='{.spec.listeners[0].allowedRoutes.namespaces.from}' 2>/dev/null)
check "listener allowedRoutes from: Selector" "$FROM" "Selector"
SEL=$(kubectl get gateway shared -n infra -o jsonpath='{.spec.listeners[0].allowedRoutes.namespaces.selector.matchLabels.gateway-access}' 2>/dev/null)
check "selector matches gateway-access: granted" "$SEL" "granted"
NSL=$(kubectl get ns web-app -o jsonpath='{.metadata.labels.gateway-access}' 2>/dev/null)
check "namespace web-app labeled gateway-access=granted" "$NSL" "granted"

check "HTTPRoute web still in web-app" "$(kubectl get httproute web -n web-app -o jsonpath='{.metadata.name}' 2>/dev/null)" "web"
kubectl get httproute web -n infra >/dev/null 2>&1 \
  && bad "a route copy exists in infra; moving it was forbidden" \
  || ok "no route copy in infra"

ACC=""
for _ in $(seq 1 10); do
  ACC=$(kubectl get httproute web -n web-app \
    -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)
  [ "$ACC" = "True" ] && break
  sleep 2
done
check "route Accepted=True" "$ACC" "True"

CODE=""
for _ in $(seq 1 10); do
  CODE=$(gw_curl)
  [ "$CODE" = "200" ] && break
  sleep 2
done
check "curl through the gateway returns 200" "$CODE" "200"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 2-6..."
kubectl delete namespace infra web-app --ignore-not-found 2>/dev/null || true
kubectl delete -f "$NGF_DEPLOY" --ignore-not-found 2>/dev/null \
  || kubectl delete namespace nginx-gateway --ignore-not-found 2>/dev/null || true
kubectl delete gatewayclass nginx --ignore-not-found 2>/dev/null || true
kubectl delete -f "$NGF_CRDS" --ignore-not-found 2>/dev/null || true
rm -f /tmp/.r2-6-setup || true
echo "✅ Drill 2-6 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
