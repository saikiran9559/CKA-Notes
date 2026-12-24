#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q02-containerd-down - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q2: containerd down on node01..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

kubectl delete pod runtime-check --ignore-not-found --force --grace-period=0 2>/dev/null || true
mkdir -p /opt/course/2
rm -f /opt/course/2/failing-service.txt

# rerun = reset: make sure it runs, then break it
$SSH 'systemctl start containerd' 2>/dev/null || true
sleep 5

# plant: stop AND disable (the enable check is part of the task)
$SSH 'systemctl disable --now containerd' >/dev/null 2>&1

# prove: node must go NotReady (kubelet notices the dead runtime)
BROKEN=""
for i in $(seq 1 40); do
  STATE=$(kubectl get node node01 --no-headers 2>/dev/null | awk '{print $2}')
  if [ "$STATE" = "NotReady" ]; then BROKEN=yes; break; fi
  sleep 4
done
if [ -z "$BROKEN" ]; then
  echo "❌ ERROR: node01 did not become NotReady; rerun setup."
  $SSH 'systemctl enable --now containerd' 2>/dev/null || true
  exit 1
fi

# kubelet must still be active: that asymmetry is the lesson
if [ "$($SSH 'systemctl is-active kubelet' 2>/dev/null)" != "active" ]; then
  echo "⚠️  kubelet is not active on node01; scenario differs from plan."
fi

touch /tmp/.mockd-q02-setup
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

echo "=== Verifying Q2 ==="

grep -qi 'containerd' /opt/course/2/failing-service.txt 2>/dev/null \
  && ok "failing-service.txt names containerd" \
  || bad "failing-service.txt missing or does not name containerd"

check "containerd active on node01" "$($SSH 'systemctl is-active containerd' 2>/dev/null)" "active"
check "containerd enabled on node01" "$($SSH 'systemctl is-enabled containerd' 2>/dev/null)" "enabled"

READY=$(kubectl get node node01 --no-headers 2>/dev/null | awk '{print $2}')
check "node01 Ready" "$READY" "Ready"

check "runtime-check Running" "$(jp pod runtime-check -o jsonpath='{.status.phase}')" "Running"
check "runtime-check on node01" "$(jp pod runtime-check -o jsonpath='{.spec.nodeName}')" "node01"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q2..."
$SSH 'systemctl enable --now containerd' 2>/dev/null || true
kubectl delete pod runtime-check --ignore-not-found --force --grace-period=0 2>/dev/null || true
rm -rf /opt/course/2 || true
rm -f /tmp/.mockd-q02-setup || true
echo "⏳ node01 may need ~30s to report Ready again."
echo "✅ Q2 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
