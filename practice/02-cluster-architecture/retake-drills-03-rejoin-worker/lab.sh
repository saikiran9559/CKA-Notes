#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/03-rejoin-worker - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 3: evicting node01 from the cluster..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  if kubectl get node node01 >/dev/null 2>&1 || [ -f /tmp/.retake-r3-setup ]; then
    : # rerun on an already-reset playground is fine
  else
    echo "❌ ERROR: this drill needs the 2-node playground."
    exit 1
  fi
fi

kubectl delete pod rejoin-check --ignore-not-found --force --grace-period=0 2>/dev/null || true
mkdir -p /opt/course/r3
rm -f /opt/course/r3/join-command.sh

if kubectl get node node01 >/dev/null 2>&1; then
  echo "resetting node01 (takes ~30s)..."
  kubectl delete node node01
  $SSH 'kubeadm reset -f >/dev/null 2>&1; rm -rf /etc/cni/net.d/* /etc/kubernetes/kubelet.conf /etc/kubernetes/pki/ca.crt' || true
fi

# prove the fault: node01 must NOT be a member
if kubectl get node node01 >/dev/null 2>&1; then
  echo "❌ ERROR: node01 still registered; rerun setup."
  exit 1
fi

touch /tmp/.retake-r3-setup
echo ""
kubectl get nodes
echo ""
echo "✅ Environment ready (node01 is gone from the cluster). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 3 ==="

F=/opt/course/r3/join-command.sh
TOKEN=$(grep -oE '[a-z0-9]{6}\.[a-z0-9]{16}' "$F" 2>/dev/null | head -1)
if [ -s "$F" ] && grep -q 'kubeadm join' "$F" && [ -n "$TOKEN" ] && grep -q 'discovery-token-ca-cert-hash' "$F"; then
  ok "join-command.sh holds a complete join command"
else
  bad "join-command.sh missing the kubeadm join with token + CA hash"
fi
if [ -n "${TOKEN:-}" ]; then
  kubeadm token list 2>/dev/null | awk '{print $1}' | grep -q "^${TOKEN}$" \
    && ok "token exists in the cluster" || bad "token from the file not found in kubeadm token list"
fi

READY=$(kubectl get node node01 --no-headers 2>/dev/null | awk '{print $2}')
check "node01 rejoined and Ready" "$READY" "Ready"
check "kubelet active on node01" "$($SSH 'systemctl is-active kubelet' 2>/dev/null)" "active"

check "rejoin-check Running" "$(kubectl get pod rejoin-check -o jsonpath='{.status.phase}' 2>/dev/null)" "Running"
check "rejoin-check on node01" "$(kubectl get pod rejoin-check -o jsonpath='{.spec.nodeName}' 2>/dev/null)" "node01"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 3..."
kubectl delete pod rejoin-check --ignore-not-found --force --grace-period=0 2>/dev/null || true
# if the student gave up mid-way, restore the cluster by joining node01 back
if ! kubectl get node node01 >/dev/null 2>&1; then
  echo "♻️  node01 still missing; auto-rejoining it..."
  JOIN=$(kubeadm token create --ttl 1h --print-join-command 2>/dev/null)
  [ -n "$JOIN" ] && $SSH "kubeadm reset -f >/dev/null 2>&1; $JOIN" || true
  for i in $(seq 1 30); do
    [ "$(kubectl get node node01 --no-headers 2>/dev/null | awk '{print $2}')" = "Ready" ] && break
    sleep 4
  done
fi
rm -rf /opt/course/r3 || true
rm -f /tmp/.retake-r3-setup || true
echo "✅ Drill 3 cleaned up (node01 back in the cluster)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
