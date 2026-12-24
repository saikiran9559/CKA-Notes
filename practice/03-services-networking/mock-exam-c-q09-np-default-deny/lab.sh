#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q09-np-default-deny - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q9: default-deny + namespace corridor..."

kubectl create namespace project-api --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace project-consumer --dry-run=client -o yaml | kubectl apply -f -
kubectl label namespace project-consumer purpose=consumer --overwrite

kubectl delete networkpolicy --all -n project-api --ignore-not-found 2>/dev/null || true
kubectl delete pod consumer-client -n project-consumer --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pod outsider-client --ignore-not-found --force --grace-period=0 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: project-api
spec:
  replicas: 1
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
      - name: api
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: api
  namespace: project-api
spec:
  selector: {app: api}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: v1
kind: Pod
metadata:
  name: consumer-client
  namespace: project-consumer
spec:
  containers:
  - name: client
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
---
apiVersion: v1
kind: Pod
metadata:
  name: outsider-client
  namespace: default
spec:
  containers:
  - name: client
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
EOF

kubectl rollout status -n project-api deploy/api --timeout=120s
kubectl wait --for=condition=Ready pod/consumer-client -n project-consumer --timeout=120s
kubectl wait --for=condition=Ready pod/outsider-client --timeout=120s

# prove the open baseline from BOTH sides
for P in "project-consumer consumer-client" "default outsider-client"; do
  NS=${P% *}; POD=${P#* }
  if ! kubectl -n "$NS" exec "$POD" -- wget -qO- -T 2 api.project-api >/dev/null 2>&1; then
    echo "❌ ERROR: $POD cannot reach the api before any policy; rerun setup."
    exit 1
  fi
done

touch /tmp/.mockc-q09-setup
echo ""
echo "✅ Environment ready (all connections open). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q9 ==="

if kubectl get networkpolicy default-deny-ingress -n project-api >/dev/null 2>&1; then
  ok "default-deny-ingress exists"
  SEL=$(jp networkpolicy default-deny-ingress -n project-api -o jsonpath='{.spec.podSelector}')
  [ "$SEL" = "{}" ] && ok "deny policy selects ALL pods (empty podSelector)" \
                    || bad "deny policy podSelector not empty (got: '$SEL')"
  PT=$(jp networkpolicy default-deny-ingress -n project-api -o jsonpath='{.spec.policyTypes[*]}')
  [ "$PT" = "Ingress" ] && ok "policyTypes exactly [Ingress]" \
                        || bad "policyTypes (got: '$PT', want: 'Ingress')"
else
  bad "NetworkPolicy default-deny-ingress not found"
fi

if kubectl get networkpolicy allow-consumers -n project-api >/dev/null 2>&1; then
  ok "allow-consumers exists"
  A=$(jp networkpolicy allow-consumers -n project-api -o jsonpath='{.spec.podSelector.matchLabels.app}')
  [ "$A" = "api" ] && ok "allow policy selects app=api" || bad "allow policy podSelector (got: '$A')"
  NSSEL=$(jp networkpolicy allow-consumers -n project-api -o jsonpath='{.spec.ingress[0].from[*].namespaceSelector.matchLabels.purpose}')
  [ "$NSSEL" = "consumer" ] && ok "from namespaceSelector purpose=consumer" \
                            || bad "namespaceSelector purpose=consumer not found (got: '$NSSEL')"
  PORT=$(jp networkpolicy allow-consumers -n project-api -o jsonpath='{.spec.ingress[0].ports[0].port}')
  [ "$PORT" = "80" ] && ok "restricted to port 80" || bad "port restriction (got: '$PORT')"
else
  bad "NetworkPolicy allow-consumers not found"
fi

conn(){ kubectl -n "$1" exec "$2" -- wget -qO- -T 2 api.project-api >/dev/null 2>&1; }

conn project-consumer consumer-client \
  && ok "consumer namespace still reaches the api" \
  || bad "consumer namespace is blocked (policy too strict)"
conn default outsider-client \
  && bad "default namespace STILL reaches the api (deny not effective)" \
  || ok "default namespace is blocked"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q9..."
kubectl delete pod outsider-client --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete namespace project-api project-consumer --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockc-q09-setup || true
echo "✅ Q9 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
