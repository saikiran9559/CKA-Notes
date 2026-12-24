#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# cluster-networking/02-service-datapath - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: the app + service; the investigation is the task.
set -euo pipefail

echo "🔧 Setting up cluster-networking scenario 02..."

kubectl delete namespace dpath --ignore-not-found 2>/dev/null || true
while kubectl get ns dpath >/dev/null 2>&1; do sleep 2; done
kubectl create namespace dpath
rm -f /root/proxy-impl.txt /root/backends.txt /root/rules.txt

kubectl create deployment web --image=nginx:1.27 --replicas=2 -n dpath
kubectl expose deployment web --port=80 -n dpath
kubectl rollout status deploy/web -n dpath --timeout=120s

# make sure endpoints are populated before the hunt starts
for i in $(seq 1 12); do
  N=$(kubectl get endpointslices -n dpath -l kubernetes.io/service-name=web \
      -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' | sed '/^$/d' | wc -l | tr -d ' ')
  [ "$N" = "2" ] && break
  sleep 5
done
[ "$N" = "2" ] || { echo "❌ ERROR: expected 2 endpoints, got $N"; exit 1; }

echo ""
echo "📋 Given: svc web in dpath, ClusterIP $(kubectl get svc web -n dpath -o jsonpath='{.spec.clusterIP}')"
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 02 verifier (computes the truth per-cluster, so it works
# on kube-proxy AND cilium playgrounds)
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying cluster-networking scenario 02 ==="

if kubectl get ds kube-proxy -n kube-system >/dev/null 2>&1; then IMPL="kube-proxy"; else IMPL="cilium"; fi
echo "(this cluster's implementation: $IMPL)"

if [ -f /root/proxy-impl.txt ]; then
  check "proxy-impl.txt" "$(tr -d '[:space:]' < /root/proxy-impl.txt)" "$IMPL"
else bad "/root/proxy-impl.txt missing"; fi

if [ -f /root/backends.txt ]; then
  WANT=$(kubectl get endpointslices -n dpath -l kubernetes.io/service-name=web \
    -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' | sed '/^$/d' | sort)
  GOT=$(sort /root/backends.txt | sed '/^$/d')
  [ "$GOT" = "$WANT" ] && ok "backends.txt matches the endpoint IPs" \
    || bad "backends.txt differs from the real endpoints"
else bad "/root/backends.txt missing"; fi

SVC_IP=$(kubectl get svc web -n dpath -o jsonpath='{.spec.clusterIP}')
if [ -s /root/rules.txt ]; then
  grep -q "$SVC_IP" /root/rules.txt \
    && ok "rules.txt carries the ClusterIP ($SVC_IP): real datapath evidence" \
    || bad "rules.txt does not contain the ClusterIP $SVC_IP"
else bad "/root/rules.txt missing or empty"; fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup
set -u
echo "🧹 Cleaning up cluster-networking scenario 02..."
kubectl delete namespace dpath --ignore-not-found 2>/dev/null || true
rm -f /root/proxy-impl.txt /root/backends.txt /root/rules.txt
echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
