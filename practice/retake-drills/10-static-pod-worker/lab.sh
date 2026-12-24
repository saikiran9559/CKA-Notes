#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/10-static-pod-worker - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 10: static pod on the worker..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this drill needs the 2-node playground ($NODES node found)."
  exit 1
fi

SPP=$($SSH 'grep staticPodPath /var/lib/kubelet/config.yaml' 2>/dev/null | awk '{print $2}')
[ -z "$SPP" ] && SPP=/etc/kubernetes/manifests
echo "$SPP" > /tmp/.retake-r10-spp

$SSH "rm -f ${SPP}/node-watchdog.yaml" 2>/dev/null || true
sleep 3
mkdir -p /opt/course/r10
rm -f /opt/course/r10/path.txt /opt/course/r10/owner.txt

touch /tmp/.retake-r10-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 10 ==="

TRUTH=$(cat /tmp/.retake-r10-spp 2>/dev/null)
GOT=$(tr -d '[:space:]' < /opt/course/r10/path.txt 2>/dev/null)
check "path.txt matches node01's staticPodPath" "$GOT" "$TRUTH"

$SSH "ls ${TRUTH}/node-watchdog.yaml" >/dev/null 2>&1 \
  && ok "manifest file present on node01" \
  || bad "no node-watchdog.yaml in ${TRUTH} on node01"

P="pod node-watchdog-node01"
check "mirror pod Running" "$(jp $P -o jsonpath='{.status.phase}')" "Running"
check "mirror pod on node01" "$(jp $P -o jsonpath='{.spec.nodeName}')" "node01"
check "owned by the Node" "$(jp $P -o jsonpath='{.metadata.ownerReferences[0].kind}')" "Node"

GOT=$(tr -d '[:space:]' < /opt/course/r10/owner.txt 2>/dev/null)
check "owner.txt says Node" "$GOT" "Node"

# the self-healing proof: delete the mirror, it must return
UID1=$(jp $P -o jsonpath='{.metadata.uid}')
kubectl delete pod node-watchdog-node01 --wait=false >/dev/null 2>&1
RECREATED=""
for i in $(seq 1 20); do
  UID2=$(jp $P -o jsonpath='{.metadata.uid}')
  if [ -n "$UID2" ] && [ "$UID2" != "$UID1" ]; then RECREATED=yes; break; fi
  sleep 3
done
[ -n "$RECREATED" ] && ok "mirror pod recreated by the kubelet after delete" \
                    || bad "mirror pod did not come back after kubectl delete"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 10..."
SPP=$(cat /tmp/.retake-r10-spp 2>/dev/null || echo /etc/kubernetes/manifests)
$SSH "rm -f ${SPP}/node-watchdog.yaml; rm -f /tmp/watchdog.log" 2>/dev/null || true
rm -rf /opt/course/r10 || true
rm -f /tmp/.retake-r10-setup /tmp/.retake-r10-spp || true
echo "✅ Drill 10 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
