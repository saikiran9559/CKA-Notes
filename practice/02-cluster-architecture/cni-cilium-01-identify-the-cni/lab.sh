#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# cni-cilium/01-identify-the-cni - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: inspection drill; just clears old answers and
# confirms this cluster actually runs Cilium.
set -euo pipefail

echo "🔧 Setting up cni-cilium scenario 01..."

rm -f /root/cni-name.txt /root/cni-conf.txt /root/pod-cidr.txt /root/agents.txt

if ! kubectl get ds cilium -n kube-system >/dev/null 2>&1; then
  echo "❌ ERROR: no cilium DaemonSet; this drill expects a Cilium playground."
  exit 1
fi
if ! ls /etc/cni/net.d/*cilium* >/dev/null 2>&1; then
  echo "❌ ERROR: no cilium CNI conf in /etc/cni/net.d; environment unexpected."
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

echo "=== Verifying cni-cilium scenario 01 ==="

if [ -f /root/cni-name.txt ]; then
  check "cni-name.txt" "$(tr -d '[:space:]' < /root/cni-name.txt | tr 'A-Z' 'a-z')" "cilium"
else bad "/root/cni-name.txt missing"; fi

if [ -f /root/cni-conf.txt ]; then
  P=$(tr -d '[:space:]' < /root/cni-conf.txt)
  if [ -f "$P" ] && echo "$P" | grep -q "^/etc/cni/net.d/" && grep -qi cilium "$P"; then
    ok "cni-conf.txt points at a real cilium conf in /etc/cni/net.d ($P)"
  else
    bad "cni-conf.txt ('$P') is not an existing cilium conf under /etc/cni/net.d"
  fi
else bad "/root/cni-conf.txt missing"; fi

if [ -f /root/pod-cidr.txt ]; then
  WANT=$(kubectl get node "$(hostname)" -o jsonpath='{.spec.podCIDR}')
  check "pod-cidr.txt" "$(tr -d '[:space:]' < /root/pod-cidr.txt)" "$WANT"
else bad "/root/pod-cidr.txt missing"; fi

if [ -f /root/agents.txt ]; then
  WANT=$(kubectl get ds cilium -n kube-system -o jsonpath='{.status.numberReady}')
  check "agents.txt (ready cilium agents)" "$(tr -d '[:space:]' < /root/agents.txt)" "$WANT"
else bad "/root/agents.txt missing"; fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup
set -u
echo "🧹 Cleaning up cni-cilium scenario 01..."
rm -f /root/cni-name.txt /root/cni-conf.txt /root/pod-cidr.txt /root/agents.txt
echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
