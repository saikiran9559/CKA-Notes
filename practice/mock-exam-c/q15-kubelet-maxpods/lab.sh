#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q15-kubelet-maxpods - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q15: kubelet maxPods..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

# backup pristine kubelet config for cleanup; restore on rerun
$SSH "[ -f /tmp/kubelet-config.yaml.orig ] && cp /tmp/kubelet-config.yaml.orig /var/lib/kubelet/config.yaml && systemctl restart kubelet || cp /var/lib/kubelet/config.yaml /tmp/kubelet-config.yaml.orig"
sleep 3

kubectl get node node01 -o jsonpath='{.status.capacity.pods}' > /tmp/.mockc-q15-old
mkdir -p /opt/course/15
rm -f /opt/course/15/old-max-pods.txt

OLD=$(cat /tmp/.mockc-q15-old)
if [ "$OLD" = "40" ]; then
  echo "❌ ERROR: node01 already reports 40 pods capacity; cleanup first, then rerun."
  exit 1
fi

touch /tmp/.mockc-q15-setup
echo ""
echo "📋 node01 current pod capacity: $OLD"
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Q15 ==="

OLD=$(cat /tmp/.mockc-q15-old 2>/dev/null)
GOT=$(tr -d '[:space:]' < /opt/course/15/old-max-pods.txt 2>/dev/null)
check "old-max-pods.txt holds the previous capacity" "$GOT" "$OLD"

CONF=$($SSH 'grep -E "^maxPods:" /var/lib/kubelet/config.yaml' 2>/dev/null | awk '{print $2}')
check "maxPods: 40 in node01 kubelet config" "$CONF" "40"

ACT=$($SSH 'systemctl is-active kubelet' 2>/dev/null)
check "kubelet active on node01" "$ACT" "active"

READY=$(kubectl get node node01 --no-headers 2>/dev/null | awk '{print $2}')
check "node01 Ready" "$READY" "Ready"

check "capacity.pods = 40" "$(kubectl get node node01 -o jsonpath='{.status.capacity.pods}' 2>/dev/null)" "40"
check "allocatable.pods = 40" "$(kubectl get node node01 -o jsonpath='{.status.allocatable.pods}' 2>/dev/null)" "40"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q15..."
$SSH "[ -f /tmp/kubelet-config.yaml.orig ] && cp /tmp/kubelet-config.yaml.orig /var/lib/kubelet/config.yaml && rm -f /tmp/kubelet-config.yaml.orig; systemctl restart kubelet" 2>/dev/null || true
rm -rf /opt/course/15 || true
rm -f /tmp/.mockc-q15-setup /tmp/.mockc-q15-old || true
echo "⏳ node01 kubelet restarted with the original config."
echo "✅ Q15 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
