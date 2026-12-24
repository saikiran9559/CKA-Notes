#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# troubleshooting/01-app-service-chain - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: service with TWO planted faults
# (selector typo + wrong targetPort).
set -euo pipefail

echo "🔧 Setting up scenario 01: broken service chain..."

kubectl create namespace shop --dry-run=client -o yaml | kubectl apply -f -
kubectl delete svc web-svc -n shop --ignore-not-found 2>/dev/null || true
kubectl delete deploy web -n shop --ignore-not-found 2>/dev/null || true
kubectl delete pod client -n shop --ignore-not-found --force --grace-period=0 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: shop
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: web-svc
  namespace: shop
spec:
  selector:
    app: webb            # FAULT 1: typo, matches nothing
  ports:
  - port: 80
    targetPort: 8080     # FAULT 2: nginx listens on 80
---
apiVersion: v1
kind: Pod
metadata:
  name: client
  namespace: shop
spec:
  containers:
  - name: curl
    image: nginx:1.27
    command: ["sleep", "3600"]
EOF

kubectl rollout status deploy/web -n shop --timeout=120s
kubectl wait --for=condition=Ready pod/client -n shop --timeout=120s

# prove the fault: endpoints must be empty
EP=$(kubectl get endpointslices -n shop -l kubernetes.io/service-name=web-svc -o jsonpath='{.items[*].endpoints[*].addresses[*]}' 2>/dev/null || true)
if [ -n "$EP" ]; then
  echo "❌ ERROR: web-svc has endpoints; the fault did not land."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deploy,svc,pod -n shop
echo ""
echo "✅ Environment ready (fault confirmed). Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 01 ==="

check "service selector fixed to app=web" "$(jp svc web-svc -n shop -o jsonpath='{.spec.selector.app}')" "web"
check "service targetPort fixed to 80"    "$(jp svc web-svc -n shop -o jsonpath='{.spec.ports[0].targetPort}')" "80"

EP=$(kubectl get endpointslices -n shop -l kubernetes.io/service-name=web-svc -o jsonpath='{.items[*].endpoints[*].addresses[*]}' 2>/dev/null)
if [ -n "$EP" ]; then ok "web-svc has endpoints ($EP)"; else bad "web-svc endpoints still empty"; fi

check "deployment untouched: selector"    "$(jp deploy web -n shop -o jsonpath='{.spec.selector.matchLabels.app}')" "web"
check "deployment untouched: image"       "$(jp deploy web -n shop -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.27"

if kubectl exec client -n shop -- curl -s --max-time 2 http://web-svc 2>/dev/null | grep -q "Welcome to nginx"; then
  ok "client reaches the app through the service"
else
  bad "curl from client to web-svc still fails"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup
set -u
echo "🧹 Cleaning up scenario 01..."
kubectl delete pod client -n shop --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete namespace shop --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
