#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# cluster-networking/04-short-names - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 04 setup: db service in prod, client pod in tools, bare
# "db" not resolvable from the client (by default search domains).
set -euo pipefail

echo "🔧 Setting up cluster-networking scenario 04..."

kubectl delete namespace tools prod --ignore-not-found 2>/dev/null || true
for NS in tools prod; do
  while kubectl get ns "$NS" >/dev/null 2>&1; do sleep 2; done
done
kubectl create namespace tools
kubectl create namespace prod

kubectl create deployment db --image=nginx:1.27 -n prod
kubectl expose deployment db --port=5432 --target-port=80 -n prod
kubectl run client -n tools --image=registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3 --command -- sleep 3600

kubectl rollout status deploy/db -n prod --timeout=120s
kubectl wait --for=condition=Ready pod/client -n tools --timeout=120s

# prove the fault and the control case
if kubectl exec client -n tools -- nslookup -timeout=3 db >/dev/null 2>&1; then
  echo "❌ ERROR: bare 'db' already resolves from tools; fault did not land."
  exit 1
fi
FQ_OK=no
for i in 1 2 3 4; do
  if kubectl exec client -n tools -- nslookup -timeout=5 db.prod >/dev/null 2>&1; then
    FQ_OK=yes; break
  fi
  sleep 5
done
if [ "$FQ_OK" != "yes" ]; then
  echo "❌ ERROR: db.prod does not resolve; cluster DNS problem, not the drill."
  echo "   Triage: k get deploy coredns -n kube-system; k rollout restart deploy/coredns -n kube-system"
  exit 1
fi

echo ""
echo "✅ Environment ready (fault confirmed). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying cluster-networking scenario 04 ==="

check "pod client Running" "$(kubectl get po client -n tools -o jsonpath='{.status.phase}' 2>/dev/null)" "Running"
check "image still the dnsutils image" "$(kubectl get po client -n tools -o jsonpath='{.spec.containers[0].image}' 2>/dev/null)" "registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3"

SEARCH=$(kubectl get po client -n tools -o jsonpath='{.spec.dnsConfig.searches[*]}' 2>/dev/null)
echo "$SEARCH" | grep -q "prod.svc.cluster.local" \
  && ok "dnsConfig.searches carries prod.svc.cluster.local" \
  || bad "dnsConfig.searches missing prod.svc.cluster.local (got: '$SEARCH')"

WANT=$(kubectl get svc db -n prod -o jsonpath='{.spec.clusterIP}')
GOT=$(kubectl exec client -n tools -- nslookup -timeout=5 db 2>/dev/null \
      | awk '/^Name:/{f=1} f && /^Address/{print $2; exit}')
[ -n "$GOT" ] && [ "$GOT" = "$WANT" ] \
  && ok "bare 'db' resolves to prod's ClusterIP ($GOT)" \
  || bad "bare 'db' resolves to '${GOT:-nothing}' (want $WANT)"

# no cheating routes
kubectl get po client -n tools -o jsonpath='{.spec.hostAliases}' 2>/dev/null | grep -q . \
  && bad "hostAliases present: that was excluded" || ok "no hostAliases"
kubectl get svc db -n tools >/dev/null 2>&1 \
  && bad "a db Service was created in tools: that was excluded" || ok "no shadow Service in tools"
kubectl get cm coredns -n kube-system -o jsonpath='{.data.Corefile}' | grep -q "rewrite" \
  && bad "CoreDNS was modified: that was excluded" || ok "CoreDNS untouched"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup
set -u
echo "🧹 Cleaning up cluster-networking scenario 04..."
kubectl delete namespace tools prod --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
