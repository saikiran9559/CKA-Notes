#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/12-ingress-multihost - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 12: multi-host ingress..."

kubectl create namespace project-sites --dry-run=client -o yaml | kubectl apply -f -
kubectl delete ingress sites -n project-sites --ignore-not-found 2>/dev/null || true

for S in site-www site-api site-fallback; do
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${S}
  namespace: project-sites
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
  namespace: project-sites
spec:
  selector: {app: ${S}}
  ports: [{port: 80, targetPort: 80}]
EOF
done

kubectl rollout status -n project-sites deploy/site-www --timeout=120s

touch /tmp/.retake-r12-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 12 ==="

I="ingress sites -n project-sites"
check "ingressClassName nginx" "$(jp $I -o jsonpath='{.spec.ingressClassName}')" "nginx"
check "defaultBackend site-fallback:80" \
  "$(jp $I -o jsonpath='{.spec.defaultBackend.service.name}:{.spec.defaultBackend.service.port.number}')" "site-fallback:80"

WWW=$(jp $I -o jsonpath='{.spec.rules[?(@.host=="www.sites.example.com")].http.paths[0].path}/{.spec.rules[?(@.host=="www.sites.example.com")].http.paths[0].pathType}')
check "www: / Prefix" "$WWW" "//Prefix"
check "www backend" "$(jp $I -o jsonpath='{.spec.rules[?(@.host=="www.sites.example.com")].http.paths[0].backend.service.name}')" "site-www"

API=$(jp $I -o jsonpath='{range .spec.rules[?(@.host=="api.sites.example.com")].http.paths[*]}{.path}={.pathType}:{.backend.service.name} {end}')
case "$API" in
  *"/v2/status=Exact:site-api"*) ok "api: /v2/status Exact -> site-api" ;;
  *) bad "api: /v2/status Exact -> site-api not found (got: '$API')" ;;
esac
case "$API" in
  *"/v2=Prefix:site-api"*) ok "api: /v2 Prefix -> site-api" ;;
  *) bad "api: /v2 Prefix -> site-api not found (got: '$API')" ;;
esac

N=$(jp $I -o jsonpath='{.spec.rules[*].host}' | wc -w | tr -d ' ')
check "exactly two host rules" "$N" "2"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 12..."
kubectl delete namespace project-sites --ignore-not-found 2>/dev/null || true
rm -f /tmp/.retake-r12-setup || true
echo "✅ Drill 12 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
