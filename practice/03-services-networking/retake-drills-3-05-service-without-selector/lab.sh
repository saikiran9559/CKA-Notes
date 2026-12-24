#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-3/05-service-without-selector - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 3-5: the unmovable legacy backend..."

kubectl delete namespace shop legacy --ignore-not-found --wait=true 2>/dev/null || true

kubectl create namespace legacy
kubectl create namespace shop
kubectl run pg -n legacy --image=nginx:1.27-alpine --port=80
kubectl run tester -n shop --image=busybox:1.36 -- sleep 3600
kubectl wait --for=condition=Ready pod/pg -n legacy --timeout=120s
kubectl wait --for=condition=Ready pod/tester -n shop --timeout=120s

# prove the starting state: the name does not resolve to anything yet
if kubectl exec -n shop tester -- wget -qO- -T 3 http://db.shop.svc.cluster.local >/dev/null 2>&1; then
  echo "❌ ERROR: db.shop already reachable; reset failed."; exit 1
fi

touch /tmp/.r3-5-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 3-5 ==="

TYPE=$(kubectl get svc db -n shop -o jsonpath='{.spec.type}' 2>/dev/null)
check "service db is ClusterIP (no ExternalName)" "$TYPE" "ClusterIP"
SEL=$(kubectl get svc db -n shop -o jsonpath='{.spec.selector}' 2>/dev/null)
[ -z "$SEL" ] && ok "service has no selector" \
  || bad "service carries a selector ('$SEL'); the task forbids one"
PORT=$(kubectl get svc db -n shop -o jsonpath='{.spec.ports[0].port}' 2>/dev/null)
check "service port 80" "$PORT" "80"

LBL=$(kubectl get endpointslice db-1 -n shop -o jsonpath='{.metadata.labels.kubernetes\.io/service-name}' 2>/dev/null)
check "slice db-1 labeled kubernetes.io/service-name=db" "$LBL" "db"
AT=$(kubectl get endpointslice db-1 -n shop -o jsonpath='{.addressType}' 2>/dev/null)
check "addressType IPv4" "$AT" "IPv4"

PG_IP=$(kubectl get pod pg -n legacy -o jsonpath='{.status.podIP}' 2>/dev/null)
EP_IP=$(kubectl get endpointslice db-1 -n shop -o jsonpath='{.endpoints[0].addresses[0]}' 2>/dev/null)
check "endpoint IP is the pg pod's current IP" "$EP_IP" "$PG_IP"
RDY=$(kubectl get endpointslice db-1 -n shop -o jsonpath='{.endpoints[0].conditions.ready}' 2>/dev/null)
check "endpoint marked ready" "$RDY" "true"

kubectl exec -n shop tester -- wget -qO- -T 3 http://db.shop.svc.cluster.local >/dev/null 2>&1 \
  && ok "tester reaches the legacy pod through db.shop.svc.cluster.local" \
  || bad "wget through the service still fails"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 3-5..."
kubectl delete namespace shop legacy --ignore-not-found 2>/dev/null || true
rm -f /tmp/.r3-5-setup || true
echo "✅ Drill 3-5 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
