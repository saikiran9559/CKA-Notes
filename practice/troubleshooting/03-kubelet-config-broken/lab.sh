#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# troubleshooting/03-kubelet-config-broken - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 03 setup: breaks the kubelet's clientCAFile path on the
# worker and restarts it. Backup of the config goes to the worker's
# /tmp/kubelet-config.yaml.orig.
set -euo pipefail

echo "🔧 Setting up scenario 03: kubelet config broken..."

WORKER=$(kubectl get nodes --no-headers | grep -v "control-plane\|master" | awk '{print $1}' | head -1)
if [ -z "$WORKER" ]; then
  echo "❌ ERROR: no worker node; use the kubernetes-kubeadm-2nodes playground."
  exit 1
fi
echo "$WORKER" > /tmp/.broken-kubelet-node
echo "📍 Target worker: $WORKER"

ssh -o StrictHostKeyChecking=no "$WORKER" '
  set -e
  # restore first if a previous run left it broken (idempotent)
  if [ -f /tmp/kubelet-config.yaml.orig ]; then
    cp /tmp/kubelet-config.yaml.orig /var/lib/kubelet/config.yaml
  fi
  cp /var/lib/kubelet/config.yaml /tmp/kubelet-config.yaml.orig
  sed -i "s|clientCAFile: .*|clientCAFile: /etc/kubernetes/pki/ca-wrong.crt|" /var/lib/kubelet/config.yaml
  systemctl restart kubelet || true
'

echo "⏳ waiting for the node to go NotReady (~40-60s)..."
for i in $(seq 1 18); do
  STATE=$(kubectl get node "$WORKER" --no-headers | awk '{print $2}')
  [ "$STATE" != "Ready" ] && break
  sleep 5
done

STATE=$(kubectl get node "$WORKER" --no-headers | awk '{print $2}')
if [ "$STATE" = "Ready" ]; then
  echo "❌ ERROR: $WORKER still Ready; the fault did not land."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get nodes
echo ""
echo "✅ Environment ready (node confirmed NotReady). Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying scenario 03 ==="

WORKER=$(cat /tmp/.broken-kubelet-node 2>/dev/null || true)
if [ -z "$WORKER" ]; then
  bad "marker /tmp/.broken-kubelet-node missing; rerun "bash lab.sh setup""
  echo "=== $PASS passed, $FAIL failed ==="; exit 1
fi
echo "worker: $WORKER"

STATE=$(kubectl get node "$WORKER" --no-headers 2>/dev/null | awk '{print $2}')
[ "$STATE" = "Ready" ] && ok "node $WORKER is Ready" || bad "node $WORKER is $STATE"

ACTIVE=$(ssh -o StrictHostKeyChecking=no "$WORKER" 'systemctl is-active kubelet' 2>/dev/null)
[ "$ACTIVE" = "active" ] && ok "kubelet active on $WORKER" || bad "kubelet state: ${ACTIVE:-unreachable}"

RESTARTING=$(ssh -o StrictHostKeyChecking=no "$WORKER" \
  'systemctl show kubelet -p NRestarts --value' 2>/dev/null || echo "?")
ok "kubelet NRestarts since boot: ${RESTARTING:-?} (informational)"

if ssh -o StrictHostKeyChecking=no "$WORKER" \
  'grep -q "clientCAFile: /etc/kubernetes/pki/ca.crt" /var/lib/kubelet/config.yaml' 2>/dev/null; then
  ok "clientCAFile points back at the real ca.crt"
else
  bad "clientCAFile in /var/lib/kubelet/config.yaml still wrong"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup: restores the kubelet config from backup.
set -u
echo "🧹 Cleaning up scenario 03..."
WORKER=$(cat /tmp/.broken-kubelet-node 2>/dev/null || true)
if [ -n "$WORKER" ]; then
  ssh -o StrictHostKeyChecking=no "$WORKER" '
    if [ -f /tmp/kubelet-config.yaml.orig ]; then
      cp /tmp/kubelet-config.yaml.orig /var/lib/kubelet/config.yaml
      rm -f /tmp/kubelet-config.yaml.orig
    fi
    systemctl restart kubelet
  ' 2>/dev/null || echo "⚠️  could not reach $WORKER"
  rm -f /tmp/.broken-kubelet-node
fi
echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
