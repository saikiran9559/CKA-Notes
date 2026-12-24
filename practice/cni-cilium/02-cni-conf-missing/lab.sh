#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# cni-cilium/02-cni-conf-missing - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: removes the node's CNI conf (backup kept),
# then creates a pod that cannot get a sandbox.
set -euo pipefail

echo "🔧 Setting up cni-cilium scenario 02..."

# restore first on reruns
if ls /tmp/.cni-backup/* >/dev/null 2>&1; then
  sudo cp /tmp/.cni-backup/* /etc/cni/net.d/
  sleep 5
fi

if ! ls /etc/cni/net.d/* >/dev/null 2>&1; then
  echo "❌ ERROR: /etc/cni/net.d is already empty; unexpected environment."
  exit 1
fi

mkdir -p /tmp/.cni-backup
sudo cp /etc/cni/net.d/* /tmp/.cni-backup/

kubectl delete namespace cnifix --ignore-not-found 2>/dev/null || true
while kubectl get ns cnifix >/dev/null 2>&1; do sleep 2; done
kubectl create namespace cnifix

# the fault: no CNI config = no new sandboxes
sudo rm -f /etc/cni/net.d/*

kubectl run victim -n cnifix --image=busybox:1.36 --command -- sleep 3600

# prove it: victim must NOT reach Running
echo "⏳ confirming the pod is stuck (ContainerCreating)..."
sleep 25
PHASE=$(kubectl get po victim -n cnifix -o jsonpath='{.status.phase}' 2>/dev/null)
READY=$(kubectl get po victim -n cnifix -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
if [ "$READY" = "true" ]; then
  echo "❌ ERROR: victim is running; fault did not land (agent rewrote the conf?)."
  exit 1
fi

echo ""
kubectl get po victim -n cnifix
echo ""
echo "✅ Environment ready (fault confirmed). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying cni-cilium scenario 02 ==="

STATE=$(kubectl get node "$(hostname)" --no-headers 2>/dev/null | awk '{print $2}')
[ "$STATE" = "Ready" ] && ok "node $(hostname) Ready" || bad "node is $STATE"

if ls /etc/cni/net.d/*cilium* >/dev/null 2>&1; then
  ok "cilium CNI conf back in /etc/cni/net.d"
else
  bad "/etc/cni/net.d still has no cilium conf"
fi

PHASE=$(kubectl get po victim -n cnifix -o jsonpath='{.status.phase}' 2>/dev/null)
READY=$(kubectl get po victim -n cnifix -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
[ "$PHASE" = "Running" ] && [ "$READY" = "true" ] \
  && ok "pod victim Running and ready" \
  || bad "victim phase=$PHASE ready=$READY (containerd rechecks ~1/min; wait a moment and rerun)"

CIL=$(kubectl get ds cilium -n kube-system -o jsonpath='{.status.numberReady}' 2>/dev/null)
[ "${CIL:-0}" -ge 1 ] 2>/dev/null && ok "cilium agents still healthy ($CIL ready)" \
  || bad "cilium DaemonSet unhealthy; the constraint said leave it alone"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: restores the CNI conf from backup no matter
# what state the drill ended in.
set -u
echo "🧹 Cleaning up cni-cilium scenario 02..."
if ls /tmp/.cni-backup/* >/dev/null 2>&1; then
  sudo cp /tmp/.cni-backup/* /etc/cni/net.d/ 2>/dev/null || true
  rm -rf /tmp/.cni-backup
  echo "   CNI conf restored from backup"
fi
kubectl delete namespace cnifix --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 02 cleaned up (node recovers within ~1 min if it was NotReady)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
