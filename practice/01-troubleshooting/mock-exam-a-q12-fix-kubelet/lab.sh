#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q12-fix-kubelet - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q12: broken kubelet on node01..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

kubectl delete pod success --ignore-not-found --force --grace-period=0 2>/dev/null || true

# locate the kubeadm drop-in on node01 (path differs across distro versions)
CONF=$($SSH 'ls /usr/lib/systemd/system/kubelet.service.d/10-kubeadm.conf 2>/dev/null || ls /etc/systemd/system/kubelet.service.d/10-kubeadm.conf 2>/dev/null')
if [ -z "$CONF" ]; then
  echo "❌ ERROR: could not find 10-kubeadm.conf on node01."
  exit 1
fi
echo "$CONF" > /tmp/.mock-q12-conf-path

# restore first (rerun = reset), then back up pristine copy
$SSH "[ -f /tmp/10-kubeadm.conf.orig ] && cp /tmp/10-kubeadm.conf.orig $CONF || cp $CONF /tmp/10-kubeadm.conf.orig"

# plant the fault: point ExecStart at a non-existent binary path
$SSH "sed -i 's|/usr/bin/kubelet|/usr/local/bin/kubelet|g' $CONF && systemctl daemon-reload && systemctl restart kubelet" || true

# prove the fault: node must go NotReady (kubelet lease ~40s)
echo "waiting for node01 to turn NotReady (can take ~60s)..."
BROKEN=""
for i in $(seq 1 30); do
  STATE=$(kubectl get node node01 --no-headers 2>/dev/null | awk '{print $2}')
  if [ "$STATE" = "NotReady" ]; then BROKEN=yes; break; fi
  sleep 4
done
if [ -z "$BROKEN" ]; then
  echo "❌ ERROR: node01 did not become NotReady; fault did not land. Rerun setup."
  exit 1
fi

touch /tmp/.mock-q12-setup
echo ""
kubectl get nodes
echo ""
echo "✅ Environment ready (node01 confirmed NotReady). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q12 ==="

ACT=$($SSH 'systemctl is-active kubelet' 2>/dev/null)
check "kubelet active on node01" "$ACT" "active"

READY=$(kubectl get node node01 --no-headers 2>/dev/null | awk '{print $2}')
check "node01 Ready" "$READY" "Ready"

check "pod success Running" "$(jp pod success -o jsonpath='{.status.phase}')" "Running"
check "pod success image" "$(jp pod success -o jsonpath='{.spec.containers[0].image}')" "nginx:1-alpine"
check "pod success on node01" "$(jp pod success -o jsonpath='{.spec.nodeName}')" "node01"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q12..."
CONF=$(cat /tmp/.mock-q12-conf-path 2>/dev/null)
if [ -n "${CONF:-}" ]; then
  $SSH "[ -f /tmp/10-kubeadm.conf.orig ] && cp /tmp/10-kubeadm.conf.orig $CONF; rm -f /tmp/10-kubeadm.conf.orig; systemctl daemon-reload; systemctl restart kubelet" 2>/dev/null || true
fi
kubectl delete pod success --ignore-not-found --force --grace-period=0 2>/dev/null || true
rm -f /tmp/.mock-q12-setup /tmp/.mock-q12-conf-path || true
echo "⏳ node01 may need ~30s to report Ready again."
echo "✅ Q12 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
