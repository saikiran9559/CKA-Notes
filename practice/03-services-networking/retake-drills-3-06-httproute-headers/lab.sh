#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-3/06-httproute-headers - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GWAPI_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml"
NGF_VERSION="v1.6.2"
NGF_CRDS="https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/${NGF_VERSION}/deploy/crds.yaml"
NGF_DEPLOY="https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/${NGF_VERSION}/deploy/nodeport/deploy.yaml"
GW_NODEPORT=30080

gw_curl() {  # gw_curl <path> [extra curl args...]
  local path=$1; shift
  curl -s --max-time 5 -H 'Host: shop.example.com' "$@" \
    "http://localhost:${GW_NODEPORT}${path}" 2>/dev/null
}

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 3-6: header canary..."

kubectl apply -f "$GWAPI_URL"
kubectl apply -f "$NGF_CRDS"
kubectl apply -f "$NGF_DEPLOY"
kubectl patch svc nginx-gateway -n nginx-gateway --type=json \
  -p "[{\"op\":\"add\",\"path\":\"/spec/ports/0/nodePort\",\"value\":${GW_NODEPORT}},
      {\"op\":\"replace\",\"path\":\"/spec/externalTrafficPolicy\",\"value\":\"Cluster\"}]"
kubectl rollout status -n nginx-gateway deploy/nginx-gateway --timeout=180s

kubectl delete namespace web --ignore-not-found --wait=true 2>/dev/null || true
kubectl create namespace web

for V in main beta; do
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-${V}
  namespace: web
spec:
  replicas: 1
  selector:
    matchLabels: {app: web-${V}}
  template:
    metadata:
      labels: {app: web-${V}}
    spec:
      containers:
      - name: podinfo
        image: ghcr.io/stefanprodan/podinfo:6.5.4
        ports:
        - containerPort: 9898
---
apiVersion: v1
kind: Service
metadata:
  name: web-${V}
  namespace: web
spec:
  selector: {app: web-${V}}
  ports: [{port: 9898, targetPort: 9898}]
EOF
done

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: edge
  namespace: web
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    hostname: "shop.example.com"
EOF

kubectl rollout status -n web deploy/web-main --timeout=120s
kubectl rollout status -n web deploy/web-beta --timeout=120s

# prove the starting state: listener live, no route yet -> 404
CODE=""
for _ in $(seq 1 15); do
  CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 \
    -H 'Host: shop.example.com' "http://localhost:${GW_NODEPORT}/" 2>/dev/null)
  [ "$CODE" = "404" ] && break
  sleep 2
done
[ "$CODE" = "404" ] || { echo "❌ ERROR: expected 404 baseline, got '$CODE'."; exit 1; }

touch /tmp/.r3-6-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Drill 3-6 ==="

kubectl get httproute shop -n web >/dev/null 2>&1 \
  && ok "HTTPRoute shop exists in web" || bad "HTTPRoute shop missing in web"
# NOTE: the API server defaults weight:1 onto every backendRef, so
# grepping for "weight" always matches; detect real traffic SPLITS
# instead (a rule with a second backendRef)
MULTI=$(kubectl get httproute shop -n web \
  -o jsonpath='{range .spec.rules[*]}{.backendRefs[1].name}{end}' 2>/dev/null)
[ -z "$MULTI" ] \
  && ok "no weighted multi-backend split; the header decides" \
  || bad "a rule has multiple backendRefs (split); the header must decide"

# the gateway stack must be alive before judging the route
if ! curl -s -o /dev/null --max-time 5 "http://localhost:${GW_NODEPORT}/" 2>/dev/null; then
  bad "nothing answers on NodePort ${GW_NODEPORT}: the NGF stack is gone (another drill's cleanup removes it); rerun bash lab.sh setup"
fi
ACC=""
for _ in $(seq 1 10); do
  ACC=$(kubectl get httproute shop -n web \
    -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)
  [ "$ACC" = "True" ] && break
  sleep 2
done
check "route Accepted=True by the gateway" "$ACC" "True"

BODY=""
for _ in $(seq 1 10); do
  BODY=$(gw_curl /)
  echo "$BODY" | grep -q '"hostname"' && break
  sleep 2
done
echo "$BODY" | grep -q '"hostname": *"web-main' \
  && ok "plain request lands on web-main" \
  || bad "plain request did not reach web-main (got: $(echo "$BODY" | head -c 80))"

BETA=$(gw_curl / -H 'x-beta: yes')
echo "$BETA" | grep -q '"hostname": *"web-beta' \
  && ok "x-beta: yes lands on web-beta" \
  || bad "header request did not reach web-beta (got: $(echo "$BETA" | head -c 80))"

HDRS=$(gw_curl /headers -H 'x-beta: yes')
echo "$HDRS" | grep -qi 'x-env' && echo "$HDRS" | grep -qi 'beta' \
  && ok "filter added X-Env: beta on the way in" \
  || bad "X-Env: beta not visible at the backend; RequestHeaderModifier missing"

HDRS_MAIN=$(gw_curl /headers)
echo "$HDRS_MAIN" | grep -qi 'x-env' \
  && bad "main traffic also gets X-Env; the filter belongs to the beta rule only" \
  || ok "main traffic untouched by the filter"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 3-6..."
kubectl delete namespace web --ignore-not-found 2>/dev/null || true
kubectl delete -f "$NGF_DEPLOY" --ignore-not-found 2>/dev/null \
  || kubectl delete namespace nginx-gateway --ignore-not-found 2>/dev/null || true
kubectl delete gatewayclass nginx --ignore-not-found 2>/dev/null || true
kubectl delete -f "$NGF_CRDS" --ignore-not-found 2>/dev/null || true
rm -f /tmp/.r3-6-setup || true
echo "✅ Drill 3-6 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
