#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# cluster-networking/01-dns-records - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: one deployment, a ClusterIP svc + a headless
# twin, and a resolver pod.
set -euo pipefail

echo "🔧 Setting up cluster-networking scenario 01..."

kubectl delete namespace dnsrec --ignore-not-found 2>/dev/null || true
while kubectl get ns dnsrec >/dev/null 2>&1; do sleep 2; done
kubectl create namespace dnsrec
rm -f /root/fqdn.txt /root/headless-count.txt /root/dns-ip.txt

kubectl create deployment api --image=nginx:1.27 --replicas=2 -n dnsrec
kubectl expose deployment api --port=80 -n dnsrec
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: api-headless
  namespace: dnsrec
spec:
  clusterIP: None
  selector:
    app: api
  ports:
  - port: 80
EOF
kubectl run resolver -n dnsrec --image=registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3 --command -- sleep 3600

kubectl rollout status deploy/api -n dnsrec --timeout=120s
kubectl wait --for=condition=Ready pod/resolver -n dnsrec --timeout=120s

# prove DNS itself works before asking DNS questions (retry: a
# single lookup right after pod-Ready can time out harmlessly)
DNS_OK=no
for i in 1 2 3 4; do
  if kubectl exec resolver -n dnsrec -- nslookup -timeout=5 kubernetes.default.svc.cluster.local >/dev/null 2>&1; then
    DNS_OK=yes; break
  fi
  sleep 5
done
if [ "$DNS_OK" != "yes" ]; then
  echo "❌ ERROR: cluster DNS is not answering; fix that before this drill."
  echo "   Triage: k get deploy coredns -n kube-system   (scaled to 0?)"
  echo "           k get cm coredns -n kube-system -o jsonpath='{.data.Corefile}'  (leftover edits?)"
  echo "           k rollout restart deploy/coredns -n kube-system  (then rerun setup)"
  exit 1
fi

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying cluster-networking scenario 01 ==="

if [ -f /root/fqdn.txt ]; then
  check "fqdn.txt" "$(tr -d '[:space:]' < /root/fqdn.txt)" "api.dnsrec.svc.cluster.local"
else bad "/root/fqdn.txt missing"; fi

if [ -f /root/headless-count.txt ]; then
  WANT=$(kubectl get endpointslices -n dnsrec -l kubernetes.io/service-name=api-headless \
    -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' | sed '/^$/d' | wc -l | tr -d ' ')
  check "headless-count.txt matches ready endpoints" \
    "$(tr -d '[:space:]' < /root/headless-count.txt)" "$WANT"
else bad "/root/headless-count.txt missing"; fi

if [ -f /root/dns-ip.txt ]; then
  WANT=$(kubectl get svc kube-dns -n kube-system -o jsonpath='{.spec.clusterIP}')
  check "dns-ip.txt is the kube-dns ClusterIP" "$(tr -d '[:space:]' < /root/dns-ip.txt)" "$WANT"
else bad "/root/dns-ip.txt missing"; fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup
set -u
echo "🧹 Cleaning up cluster-networking scenario 01..."
kubectl delete namespace dnsrec --ignore-not-found 2>/dev/null || true
rm -f /root/fqdn.txt /root/headless-count.txt /root/dns-ip.txt
echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
