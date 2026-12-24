#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q11-pod-dns-config - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q11: pod dnsConfig..."

kubectl create namespace project-dns --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod resolver -n project-dns --ignore-not-found --force --grace-period=0 2>/dev/null || true
mkdir -p /opt/course/11
rm -f /opt/course/11/resolv.conf

kubectl -n kube-system get svc kube-dns >/dev/null

touch /tmp/.mockc-q11-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q11 ==="

DNSIP=$(kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}')

P="pod resolver -n project-dns"
check "dnsPolicy None" "$(jp $P -o jsonpath='{.spec.dnsPolicy}')" "None"
check "nameserver = cluster DNS IP" "$(jp $P -o jsonpath='{.spec.dnsConfig.nameservers[0]}')" "$DNSIP"
S=$(jp $P -o jsonpath='{.spec.dnsConfig.searches[*]}')
check "searches" "$S" "project-dns.svc.cluster.local svc.cluster.local cluster.local"
ND=$(jp $P -o jsonpath='{.spec.dnsConfig.options[?(@.name=="ndots")].value}')
check "ndots option 2" "$ND" "2"

F=/opt/course/11/resolv.conf
if [ -s "$F" ] && grep -q "nameserver $DNSIP" "$F" \
   && grep -q 'project-dns.svc.cluster.local' "$F" && grep -q 'ndots:2' "$F"; then
  ok "resolv.conf file reflects the custom DNS config"
else
  bad "resolv.conf file missing or does not match the dnsConfig"
fi

# live resolv.conf must match too (file could be hand-forged)
LIVE=$(kubectl -n project-dns exec resolver -- cat /etc/resolv.conf 2>/dev/null)
echo "$LIVE" | grep -q "nameserver $DNSIP" \
  && ok "live /etc/resolv.conf uses the cluster DNS IP" \
  || bad "live /etc/resolv.conf does not contain the cluster DNS IP"

if kubectl -n project-dns exec resolver -- nslookup kubernetes.default.svc.cluster.local 2>/dev/null | grep -q 'Address: 10\.'; then
  ok "FQDN lookup works from the pod"
else
  bad "FQDN lookup fails from the pod"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q11..."
kubectl delete namespace project-dns --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/11 || true
rm -f /tmp/.mockc-q11-setup || true
echo "✅ Q11 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
