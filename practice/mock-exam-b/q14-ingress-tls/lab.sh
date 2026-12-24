#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q14-ingress-tls - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q14: Ingress with TLS..."

kubectl create namespace project-venus --dry-run=client -o yaml | kubectl apply -f -
kubectl delete ingress shop -n project-venus --ignore-not-found 2>/dev/null || true
kubectl delete secret shop-tls -n project-venus --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/14

openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
  -keyout /opt/course/14/shop.key -out /opt/course/14/shop.crt \
  -subj "/CN=shop.venus.example.com" 2>/dev/null

kubectl -n project-venus create deployment shop \
  --image=nginx:1-alpine --replicas=1 --dry-run=client -o yaml | kubectl apply -f -
kubectl -n project-venus expose deployment shop --port=80 \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout status -n project-venus deploy/shop --timeout=120s

openssl x509 -noout -subject -in /opt/course/14/shop.crt | grep -q venus

touch /tmp/.mockb-q14-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q14 ==="

check "secret type kubernetes.io/tls" "$(jp secret shop-tls -n project-venus -o jsonpath='{.type}')" "kubernetes.io/tls"

# the stored cert must be exactly the provided one
STORED=$(jp secret shop-tls -n project-venus -o jsonpath='{.data.tls\.crt}' | base64 -d 2>/dev/null \
  | openssl x509 -noout -fingerprint 2>/dev/null)
WANT=$(openssl x509 -noout -fingerprint -in /opt/course/14/shop.crt 2>/dev/null)
[ -n "$STORED" ] && [ "$STORED" = "$WANT" ] \
  && ok "secret holds the provided certificate" \
  || bad "secret cert fingerprint mismatch with /opt/course/14/shop.crt"

check "ingressClassName nginx" "$(jp ingress shop -n project-venus -o jsonpath='{.spec.ingressClassName}')" "nginx"
check "tls host" "$(jp ingress shop -n project-venus -o jsonpath='{.spec.tls[0].hosts[0]}')" "shop.venus.example.com"
check "tls secretName" "$(jp ingress shop -n project-venus -o jsonpath='{.spec.tls[0].secretName}')" "shop-tls"
check "rule host" "$(jp ingress shop -n project-venus -o jsonpath='{.spec.rules[0].host}')" "shop.venus.example.com"
check "backend service" \
  "$(jp ingress shop -n project-venus -o jsonpath='{.spec.rules[0].http.paths[0].backend.service.name}:{.spec.rules[0].http.paths[0].backend.service.port.number}')" "shop:80"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q14..."
kubectl delete namespace project-venus --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/14 || true
rm -f /tmp/.mockb-q14-setup || true
echo "✅ Q14 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
