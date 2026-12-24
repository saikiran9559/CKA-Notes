#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q03-gateway-api-migration - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GWAPI_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q3: Ingress to Gateway API migration..."

# Gateway API CRDs (idempotent)
kubectl apply -f "$GWAPI_URL"

kubectl create namespace project-r500 --dry-run=client -o yaml | kubectl apply -f -
kubectl delete httproute traffic-director -n project-r500 --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/3

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-desk
  namespace: project-r500
spec:
  replicas: 1
  selector: {matchLabels: {app: web-desk}}
  template:
    metadata: {labels: {app: web-desk}}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: web-desk
  namespace: project-r500
spec:
  selector: {app: web-desk}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-lobby
  namespace: project-r500
spec:
  replicas: 1
  selector: {matchLabels: {app: web-lobby}}
  template:
    metadata: {labels: {app: web-lobby}}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: web-lobby
  namespace: project-r500
spec:
  selector: {app: web-lobby}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: nginx
spec:
  controllerName: example.com/nginx-gateway-controller
---
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main
  namespace: project-r500
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    hostname: "r500.worldique.com"
EOF

# the old Ingress, both in the cluster and as a reference file
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: world-wide-web
  namespace: project-r500
spec:
  ingressClassName: nginx
  rules:
  - host: r500.worldique.com
    http:
      paths:
      - path: /desk
        pathType: Prefix
        backend:
          service:
            name: web-desk
            port: {number: 80}
      - path: /lobby
        pathType: Prefix
        backend:
          service:
            name: web-lobby
            port: {number: 80}
EOF
kubectl get ingress world-wide-web -n project-r500 -o yaml > /opt/course/3/ingress.yaml

# prove the starting state
kubectl get gateway main -n project-r500 >/dev/null
kubectl get ingress world-wide-web -n project-r500 >/dev/null

touch /tmp/.mock-q03-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q3 ==="

J=$(kubectl get httproute traffic-director -n project-r500 -o json 2>/dev/null)
if [ -z "$J" ]; then
  bad "HTTPRoute traffic-director not found in project-r500"
else
  ok "HTTPRoute traffic-director exists"

  echo "$J" | grep -q '"name": *"main"' \
    && ok "route attaches to Gateway main (parentRefs)" \
    || bad "parentRefs does not reference Gateway main"

  echo "$J" | grep -q 'r500.worldique.com' \
    && ok "hostname r500.worldique.com set" \
    || bad "hostname r500.worldique.com missing"

  # pair each path with its backend: the rule containing /desk must
  # reference web-desk, same for /lobby -> web-lobby
  RULES=$(kubectl get httproute traffic-director -n project-r500 \
    -o jsonpath='{range .spec.rules[*]}{.matches[*].path.value}={.backendRefs[*].name}:{.backendRefs[*].port}{"\n"}{end}' 2>/dev/null)
  echo "$RULES" | grep -q '/desk=web-desk:80' \
    && ok "/desk routes to web-desk:80" \
    || bad "/desk -> web-desk:80 pairing not found (got: $(echo $RULES))"
  echo "$RULES" | grep -q '/lobby=web-lobby:80' \
    && ok "/lobby routes to web-lobby:80" \
    || bad "/lobby -> web-lobby:80 pairing not found (got: $(echo $RULES))"
fi

if kubectl get ingress world-wide-web -n project-r500 >/dev/null 2>&1; then
  bad "old Ingress world-wide-web still exists"
else
  ok "old Ingress world-wide-web deleted"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q3..."
kubectl delete namespace project-r500 --ignore-not-found 2>/dev/null || true
kubectl delete gatewayclass nginx --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/3 || true
rm -f /tmp/.mock-q03-setup || true
# Gateway API CRDs are left installed; harmless and other labs may use them
echo "✅ Q3 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
