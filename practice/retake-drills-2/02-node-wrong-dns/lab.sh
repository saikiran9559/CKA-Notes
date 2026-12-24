#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-2/02-node-wrong-dns - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"
KCONF=/var/lib/kubelet/config.yaml
BAD_IP=10.96.0.99

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 2-2: node-local DNS fault..."

kubectl get node node01 >/dev/null 2>&1 \
  || { echo "❌ ERROR: no node01; this drill needs the 2-node Kubernetes tile."; exit 1; }

DNS_IP=$(kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}')
[ -n "$DNS_IP" ] || { echo "❌ ERROR: kube-dns service not found."; exit 1; }

# restore pristine config first so reruns start clean
if $SSH "test -f /tmp/kubelet-config.r2-2.orig"; then
  $SSH "cp /tmp/kubelet-config.r2-2.orig $KCONF && systemctl restart kubelet"
else
  $SSH "cp $KCONF /tmp/kubelet-config.r2-2.orig"
fi
kubectl delete namespace nodedns --ignore-not-found --wait=true 2>/dev/null || true

# the fault: kubelet on node01 hands out a dead resolver IP
# ($BAD_IP is inside the service CIDR but no Service owns it, so
# queries time out on ANY network; nothing external can answer them)
$SSH "sed -i 's|- ${DNS_IP}|- ${BAD_IP}|' $KCONF && systemctl restart kubelet"
sleep 3

kubectl create namespace nodedns
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: dns-check
  namespace: nodedns
spec:
  nodeName: node01
  containers:
  - name: main
    image: registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3
    command: ["sleep", "3600"]
EOF
kubectl wait --for=condition=Ready pod/dns-check -n nodedns --timeout=120s

# prove the fault: the pod's resolver must be the dead IP
kubectl exec -n nodedns dns-check -- cat /etc/resolv.conf | grep -q "$BAD_IP" \
  || { echo "❌ ERROR: pod did not inherit the broken clusterDNS; setup failed."; exit 1; }

touch /tmp/.r2-2-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 2-2 ==="

DNS_IP=$(kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}' 2>/dev/null)

$SSH "grep -A2 '^clusterDNS:' $KCONF" 2>/dev/null | grep -q -- "- ${DNS_IP}" \
  && ok "node01 kubelet clusterDNS = $DNS_IP" \
  || bad "node01 kubelet clusterDNS is not the kube-dns ClusterIP ($DNS_IP)"
check "kubelet active on node01" "$($SSH 'systemctl is-active kubelet' 2>/dev/null)" "active"

NODE=$(kubectl get pod dns-check -n nodedns -o jsonpath='{.spec.nodeName}' 2>/dev/null)
check "dns-check runs on node01" "$NODE" "node01"
DC=$(kubectl get pod dns-check -n nodedns -o jsonpath='{.spec.dnsConfig}' 2>/dev/null)
[ -z "$DC" ] && ok "no dnsConfig override on the pod" \
  || bad "pod carries a dnsConfig override; the NODE had to be fixed"

kubectl exec -n nodedns dns-check -- cat /etc/resolv.conf 2>/dev/null | grep -q "nameserver ${DNS_IP}" \
  && ok "pod resolv.conf points at $DNS_IP" \
  || bad "pod resolv.conf still wrong (recreate the pod after the kubelet fix)"

kubectl exec -n nodedns dns-check -- nslookup kubernetes.default.svc.cluster.local >/dev/null 2>&1 \
  && ok "pod resolves kubernetes.default.svc.cluster.local" \
  || bad "lookup of kubernetes.default.svc.cluster.local still fails"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 2-2..."
$SSH "test -f /tmp/kubelet-config.r2-2.orig && cp /tmp/kubelet-config.r2-2.orig $KCONF && rm -f /tmp/kubelet-config.r2-2.orig && systemctl restart kubelet" 2>/dev/null || true
kubectl delete namespace nodedns --ignore-not-found 2>/dev/null || true
rm -f /tmp/.r2-2-setup || true
echo "✅ Drill 2-2 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
