#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# troubleshooting/04-dns-down - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 04 setup: scales CoreDNS to zero, the quiet way DNS dies.
set -euo pipefail

echo "🔧 Setting up scenario 04: DNS down..."

kubectl create namespace dnsfix --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod resolver -n dnsfix --ignore-not-found --force --grace-period=0 2>/dev/null || true

kubectl run resolver -n dnsfix --image=busybox:1.36 --command -- sleep 3600
kubectl wait --for=condition=Ready pod/resolver -n dnsfix --timeout=120s

# the fault
kubectl scale deployment coredns -n kube-system --replicas=0
echo "⏳ waiting for coredns pods to terminate..."
for i in $(seq 1 12); do
  N=$(kubectl get po -n kube-system -l k8s-app=kube-dns --no-headers 2>/dev/null | wc -l | tr -d ' ')
  [ "$N" = "0" ] && break
  sleep 5
done

# prove it: lookups must fail now
if kubectl exec resolver -n dnsfix -- nslookup -timeout=3 kubernetes.default.svc.cluster.local >/dev/null 2>&1; then
  echo "❌ ERROR: DNS still works; fault did not land."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deploy coredns -n kube-system
echo ""
echo "✅ Environment ready (DNS confirmed broken). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying scenario 04 ==="

READY=$(kubectl get deploy coredns -n kube-system -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
if [ -n "$READY" ] && [ "$READY" -ge 1 ] 2>/dev/null; then
  ok "coredns ready replicas: $READY"
else
  bad "coredns readyReplicas='$READY' (want >= 1)"
fi

EP=$(kubectl get endpointslices -n kube-system -l kubernetes.io/service-name=kube-dns -o jsonpath='{.items[*].endpoints[*].addresses[*]}' 2>/dev/null)
[ -n "$EP" ] && ok "kube-dns Service has endpoints" || bad "kube-dns Service has no endpoints"

if kubectl exec resolver -n dnsfix -- nslookup -timeout=5 kubernetes.default.svc.cluster.local >/dev/null 2>&1; then
  ok "resolver pod resolves kubernetes.default.svc.cluster.local"
else
  bad "nslookup kubernetes.default.svc.cluster.local still fails from resolver"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup: makes sure CoreDNS is back, removes the ns.
set -u
echo "🧹 Cleaning up scenario 04..."
R=$(kubectl get deploy coredns -n kube-system -o jsonpath='{.spec.replicas}' 2>/dev/null)
if [ "${R:-0}" -lt 1 ] 2>/dev/null; then
  kubectl scale deployment coredns -n kube-system --replicas=2
  echo "   coredns scaled back to 2"
fi
kubectl delete namespace dnsfix --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
