#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q13-cni-csi-cri-facts - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q13: extension interfaces..."

mkdir -p /opt/course/13
rm -f /opt/course/13/extensions.txt

if [ ! -d /etc/cni/net.d ]; then
  echo "❌ ERROR: /etc/cni/net.d missing; run on the controlplane."
  exit 1
fi

touch /tmp/.mockb-q13-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q13 ==="

F=/opt/course/13/extensions.txt
if [ ! -s "$F" ]; then
  bad "$F missing or empty"
  echo ""; echo "=== $PASS passed, $FAIL failed ==="; return 1
fi

line(){ grep -i "^$1:" "$F" | head -1 | cut -d: -f2- | sed 's/^ *//;s/ *$//'; }

# ground truth, computed the same way the student should
CONF=$(ls /etc/cni/net.d/ 2>/dev/null | head -1)
CNI_EXPECT=""
case "$CONF" in
  *cilium*) CNI_EXPECT="cilium" ;;
  *calico*) CNI_EXPECT="calico" ;;
  *flannel*) CNI_EXPECT="flannel" ;;
  *weave*) CNI_EXPECT="weave" ;;
esac

GOT=$(line cni-plugin | tr '[:upper:]' '[:lower:]')
if [ -n "$CNI_EXPECT" ] && echo "$GOT" | grep -q "$CNI_EXPECT"; then
  ok "cni-plugin: $GOT"
else
  bad "cni-plugin (got: '$GOT', config file suggests: '${CNI_EXPECT:-unknown}')"
fi

GOT=$(line cni-config)
if [ -n "$GOT" ] && [ -f "$GOT" ] && echo "$GOT" | grep -q '^/etc/cni/net.d/'; then
  ok "cni-config: $GOT exists"
else
  bad "cni-config '$GOT' is not an existing file under /etc/cni/net.d/"
fi

SOCK_TRUTH=$(grep -o 'containerRuntimeEndpoint: .*' /var/lib/kubelet/config.yaml 2>/dev/null | awk '{print $2}' | tr -d '"')
[ -z "$SOCK_TRUTH" ] && SOCK_TRUTH=$(crictl info 2>/dev/null | grep -o '"containerdEndpoint": "[^"]*"' | cut -d'"' -f4)
GOT=$(line cri-socket)
NORM_GOT=${GOT#unix://}; NORM_TRUTH=${SOCK_TRUTH#unix://}
if [ -n "$GOT" ] && [ -n "$NORM_TRUTH" ] && [ "$NORM_GOT" = "$NORM_TRUTH" ]; then
  ok "cri-socket: $GOT"
elif [ -n "$GOT" ] && echo "$GOT" | grep -q 'containerd.sock'; then
  ok "cri-socket points at the containerd socket ($GOT)"
else
  bad "cri-socket (got: '$GOT', kubelet says: '${SOCK_TRUTH:-unknown}')"
fi

TRUTH=$(kubectl get node controlplane -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}' 2>/dev/null)
GOT=$(line cri-version)
[ -n "$GOT" ] && [ "$GOT" = "$TRUTH" ] && ok "cri-version: $GOT" \
  || bad "cri-version (got: '$GOT', node reports: '$TRUTH')"

TRUTH=$(kubectl get csidrivers --no-headers 2>/dev/null | wc -l | tr -d ' ')
GOT=$(line csi-drivers)
[ "$GOT" = "$TRUTH" ] && ok "csi-drivers: $GOT" \
  || bad "csi-drivers (got: '$GOT', cluster has: '$TRUTH')"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q13..."
rm -rf /opt/course/13 || true
rm -f /tmp/.mockb-q13-setup || true
echo "✅ Q13 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
