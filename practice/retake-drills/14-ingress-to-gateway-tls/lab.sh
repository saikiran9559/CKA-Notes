#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/14-ingress-to-gateway-tls - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GWAPI_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 14: Ingress-with-TLS conversion..."

kubectl apply -f "$GWAPI_URL"
kubectl create namespace project-store --dry-run=client -o yaml | kubectl apply -f -
kubectl delete httproute store -n project-store --ignore-not-found 2>/dev/null || true
kubectl delete gateway store-gateway -n project-store --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/r14

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: nginx
spec:
  controllerName: example.com/nginx-gateway-controller
EOF

for S in store-web store-cart; do
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${S}
  namespace: project-store
spec:
  replicas: 1
  selector:
    matchLabels: {app: ${S}}
  template:
    metadata:
      labels: {app: ${S}}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: ${S}
  namespace: project-store
spec:
  selector: {app: ${S}}
  ports: [{port: 80, targetPort: 80}]
EOF
done

# the existing TLS secret that must be REUSED
if ! kubectl get secret store-tls -n project-store >/dev/null 2>&1; then
  openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
    -keyout /tmp/.r14.key -out /tmp/.r14.crt \
    -subj "/CN=store.example.com" 2>/dev/null
  kubectl -n project-store create secret tls store-tls \
    --cert=/tmp/.r14.crt --key=/tmp/.r14.key
  rm -f /tmp/.r14.key /tmp/.r14.crt
fi
kubectl get secret store-tls -n project-store -o jsonpath='{.metadata.uid}' > /tmp/.retake-r14-secret-uid

# the legacy ingress, live and as a reference file
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: store
  namespace: project-store
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - store.example.com
    secretName: store-tls
  rules:
  - host: store.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: store-web
            port: {number: 80}
      - path: /cart
        pathType: Prefix
        backend:
          service:
            name: store-cart
            port: {number: 80}
EOF
kubectl get ingress store -n project-store -o yaml > /opt/course/r14/old-ingress.yaml

kubectl rollout status -n project-store deploy/store-web --timeout=120s

touch /tmp/.retake-r14-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 14 ==="

G="gateway store-gateway -n project-store"
check "gatewayClassName nginx" "$(jp $G -o jsonpath='{.spec.gatewayClassName}')" "nginx"
check "listener https HTTPS/443" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].protocol}:{.spec.listeners[?(@.name=="https")].port}')" "HTTPS:443"
check "listener hostname" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].hostname}')" "store.example.com"
check "TLS mode Terminate" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].tls.mode}')" "Terminate"
check "certificateRef = store-tls (the EXISTING secret)" \
  "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].tls.certificateRefs[0].name}')" "store-tls"

R="httproute store -n project-store"
check "route parentRef store-gateway" "$(jp $R -o jsonpath='{.spec.parentRefs[0].name}')" "store-gateway"
jp $R -o jsonpath='{.spec.hostnames[*]}' | grep -q 'store.example.com' \
  && ok "route hostname store.example.com" || bad "route hostname missing"
RULES=$(jp $R -o jsonpath='{range .spec.rules[*]}{.matches[*].path.value}={.backendRefs[*].name}:{.backendRefs[*].port} {end}')
case "$RULES" in *"/=store-web:80"*) ok "/ -> store-web:80" ;; *) bad "/ -> store-web:80 not found (got: '$RULES')" ;; esac
case "$RULES" in *"/cart=store-cart:80"*) ok "/cart -> store-cart:80" ;; *) bad "/cart -> store-cart:80 not found (got: '$RULES')" ;; esac

# the lesson check: NO tls/cert config may appear on the route
if jp $R -o json | grep -qiE '"tls"|certificateRef'; then
  bad "the HTTPRoute carries TLS config; certificates belong on the Gateway listener"
else
  ok "HTTPRoute is free of TLS config (certs live on the Gateway)"
fi

kubectl get ingress store -n project-store >/dev/null 2>&1 \
  && bad "old Ingress store still exists" || ok "old Ingress deleted"
check "secret store-tls untouched (same UID)" \
  "$(jp secret store-tls -n project-store -o jsonpath='{.metadata.uid}')" \
  "$(cat /tmp/.retake-r14-secret-uid 2>/dev/null)"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 14..."
kubectl delete namespace project-store --ignore-not-found 2>/dev/null || true
kubectl delete gatewayclass nginx --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/r14 || true
rm -f /tmp/.retake-r14-setup /tmp/.retake-r14-secret-uid || true
echo "✅ Drill 14 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
