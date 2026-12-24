#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q05-gateway-tls - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GWAPI_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q5: Gateway TLS..."

kubectl apply -f "$GWAPI_URL"
kubectl create namespace project-west --dry-run=client -o yaml | kubectl apply -f -
kubectl delete httproute web-route web-redirect -n project-west --ignore-not-found 2>/dev/null || true
kubectl delete gateway web-gateway -n project-west --ignore-not-found 2>/dev/null || true
kubectl delete secret web-tls -n project-west --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/5

openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
  -keyout /opt/course/5/web.key -out /opt/course/5/web.crt \
  -subj "/CN=web.west.example.com" 2>/dev/null

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: nginx
spec:
  controllerName: example.com/nginx-gateway-controller
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: project-west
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
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: project-west
spec:
  selector: {app: web}
  ports: [{port: 80, targetPort: 80}]
EOF

kubectl rollout status -n project-west deploy/web --timeout=120s

touch /tmp/.mockd-q05-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q5 ==="

check "secret type kubernetes.io/tls" "$(jp secret web-tls -n project-west -o jsonpath='{.type}')" "kubernetes.io/tls"
STORED=$(jp secret web-tls -n project-west -o jsonpath='{.data.tls\.crt}' | base64 -d 2>/dev/null | openssl x509 -noout -fingerprint 2>/dev/null)
WANT=$(openssl x509 -noout -fingerprint -in /opt/course/5/web.crt 2>/dev/null)
[ -n "$STORED" ] && [ "$STORED" = "$WANT" ] \
  && ok "secret holds the provided certificate" \
  || bad "secret cert does not match /opt/course/5/web.crt"

G="gateway web-gateway -n project-west"
check "gatewayClassName nginx" "$(jp $G -o jsonpath='{.spec.gatewayClassName}')" "nginx"
check "http listener 80" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="http")].protocol}:{.spec.listeners[?(@.name=="http")].port}')" "HTTP:80"
check "https listener 443" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].protocol}:{.spec.listeners[?(@.name=="https")].port}')" "HTTPS:443"
check "https hostname" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].hostname}')" "web.west.example.com"
check "TLS mode Terminate" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].tls.mode}')" "Terminate"
check "certificateRef web-tls" "$(jp $G -o jsonpath='{.spec.listeners[?(@.name=="https")].tls.certificateRefs[0].name}')" "web-tls"

R="httproute web-route -n project-west"
check "web-route parent sectionName https" "$(jp $R -o jsonpath='{.spec.parentRefs[0].name}/{.spec.parentRefs[0].sectionName}')" "web-gateway/https"
jp $R -o jsonpath='{.spec.hostnames[*]}' | grep -q 'web.west.example.com' \
  && ok "web-route hostname set" || bad "web-route hostname missing"
check "web-route backend web:80" "$(jp $R -o jsonpath='{.spec.rules[0].backendRefs[0].name}:{.spec.rules[0].backendRefs[0].port}')" "web:80"

RD="httproute web-redirect -n project-west"
check "web-redirect parent sectionName http" "$(jp $RD -o jsonpath='{.spec.parentRefs[0].name}/{.spec.parentRefs[0].sectionName}')" "web-gateway/http"
check "RequestRedirect filter" "$(jp $RD -o jsonpath='{.spec.rules[0].filters[0].type}')" "RequestRedirect"
check "redirect scheme https" "$(jp $RD -o jsonpath='{.spec.rules[0].filters[0].requestRedirect.scheme}')" "https"
check "redirect status 301" "$(jp $RD -o jsonpath='{.spec.rules[0].filters[0].requestRedirect.statusCode}')" "301"
BR=$(jp $RD -o jsonpath='{.spec.rules[0].backendRefs[*].name}')
[ -z "$BR" ] && ok "redirect route has no backendRefs" \
             || bad "redirect route must not carry backendRefs (got: '$BR')"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q5..."
kubectl delete namespace project-west --ignore-not-found 2>/dev/null || true
kubectl delete gatewayclass nginx --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/5 || true
rm -f /tmp/.mockd-q05-setup || true
echo "✅ Q5 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
