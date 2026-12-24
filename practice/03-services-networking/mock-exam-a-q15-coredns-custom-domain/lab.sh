#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q15-coredns-custom-domain - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q15: CoreDNS custom domain..."

mkdir -p /opt/course/15
rm -f /opt/course/15/coredns_backup.yaml

# pristine copy for cleanup (only on first run)
if [ ! -f /tmp/.mock-q15-coredns-orig.yaml ]; then
  kubectl -n kube-system get cm coredns -o yaml > /tmp/.mock-q15-coredns-orig.yaml
fi

# prove baseline DNS health with a full FQDN (busybox nslookup does
# not walk search domains, short names would false-negative here)
kubectl delete pod q15-dnscheck --ignore-not-found --force --grace-period=0 2>/dev/null || true
if ! kubectl run q15-dnscheck --image=busybox:1.36 --restart=Never --rm -i --quiet \
    --command -- nslookup kubernetes.default.svc.cluster.local 2>/dev/null | grep -q 'Address'; then
  echo "❌ ERROR: baseline cluster DNS is broken; fix that before this question."
  exit 1
fi

touch /tmp/.mock-q15-setup
echo ""
echo "✅ Environment ready (cluster DNS confirmed working). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q15 ==="

F=/opt/course/15/coredns_backup.yaml
if [ -s "$F" ] && grep -q 'kind: ConfigMap' "$F" && grep -q 'Corefile' "$F"; then
  ok "backup file holds the CoreDNS ConfigMap"
else
  bad "backup file missing or not the CoreDNS ConfigMap YAML"
fi

dns(){ kubectl run "q15-v-$RANDOM" --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup "$1" 2>/dev/null; }

OUT=$(dns kubernetes.default.svc.custom-domain)
if echo "$OUT" | grep -q "Name:.*custom-domain" || echo "$OUT" | grep -A1 'custom-domain\|cluster.local' | grep -q 'Address: 10\.'; then
  ok "kubernetes.default.svc.custom-domain resolves"
else
  bad "kubernetes.default.svc.custom-domain does not resolve"
fi

OUT2=$(dns kubernetes.default.svc.cluster.local)
if echo "$OUT2" | grep -q 'Address: 10\.'; then
  ok "kubernetes.default.svc.cluster.local still resolves"
else
  bad "cluster.local resolution broken by the change"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q15..."
if [ -f /tmp/.mock-q15-coredns-orig.yaml ]; then
  kubectl apply -f /tmp/.mock-q15-coredns-orig.yaml 2>/dev/null || true
  kubectl -n kube-system rollout restart deploy coredns 2>/dev/null || true
  rm -f /tmp/.mock-q15-coredns-orig.yaml
fi
rm -rf /opt/course/15 || true
rm -f /tmp/.mock-q15-setup || true
echo "✅ Q15 cleaned up (original CoreDNS config restored)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
