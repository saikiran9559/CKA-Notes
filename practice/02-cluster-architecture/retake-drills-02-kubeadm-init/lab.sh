#!/usr/bin/env bash
# retake-drills/02-kubeadm-init - combined lab runner
# Runs on the SAME Ubuntu VM as drill 01 (packages must be installed).
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 2: pre-flight..."

if ! command -v kubeadm >/dev/null 2>&1; then
  echo "❌ kubeadm not installed. This drill is part 2 of a pair: installing"
  echo "   kubeadm/containerd IS Drill 1's task, on this same machine."
  echo "   Either solve Drill 1 now:   bash ../01-deb-cri-setup/lab.sh setup"
  echo "   or fast-forward past it:    bash ../01-deb-cri-setup/solution.sh"
  exit 1
fi
if [ "$(systemctl is-active containerd 2>/dev/null)" != "active" ]; then
  echo "❌ containerd not running; finish Drill 1 first (or fast-forward:"
  echo "   bash ../01-deb-cri-setup/solution.sh)."
  exit 1
fi

# rerun = reset: tear a previous cluster down so the drill repeats
if [ -f /etc/kubernetes/admin.conf ]; then
  echo "♻️  existing cluster found; resetting so you can re-practice..."
  kubeadm reset -f >/dev/null 2>&1 || true
  rm -rf /etc/cni/net.d/* "$HOME/.kube" 2>/dev/null || true
  systemctl restart containerd
  sleep 3
fi

mkdir -p /opt/course/r2
rm -f /opt/course/r2/init-command.sh
swapoff -a 2>/dev/null || true

touch /tmp/.retake-r2-setup
echo ""
echo "✅ Environment ready (packages present, no cluster). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
export KUBECONFIG="$HOME/.kube/config"

echo "=== Verifying Drill 2 ==="

[ -s "$HOME/.kube/config" ] && ok "~/.kube/config present" || bad "~/.kube/config missing"
kubectl get nodes >/dev/null 2>&1 && ok "kubectl works via ~/.kube/config" \
  || bad "kubectl cannot reach the cluster"

F=/opt/course/r2/init-command.sh
if [ -s "$F" ] && grep -q 'kubeadm init' "$F" && grep -q 'pod-network-cidr=10.244.0.0/16' "$F"; then
  ok "init-command.sh holds the init command with the CIDR"
else
  bad "init-command.sh missing 'kubeadm init ... --pod-network-cidr=10.244.0.0/16'"
fi

NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
READY=$(kubectl get node "$NODE" --no-headers 2>/dev/null | awk '{print $2}')
case "$READY" in
  Ready*) ok "node $NODE Ready" ;;
  *) bad "node not Ready (got: '${READY:-none}')" ;;
esac

TAINTS=$(kubectl get node "$NODE" -o jsonpath='{.spec.taints[*].key}' 2>/dev/null)
case "$TAINTS" in
  *control-plane*) bad "control-plane taint still present" ;;
  *) ok "control-plane taint removed" ;;
esac

CNI=$(kubectl -n kube-flannel get pods --no-headers 2>/dev/null | grep -c Running)
[ "${CNI:-0}" -ge 1 ] && ok "flannel Running" || bad "flannel pods not Running in kube-flannel"
DNS=$(kubectl -n kube-system get pods -l k8s-app=kube-dns --no-headers 2>/dev/null | grep -c Running)
[ "${DNS:-0}" -ge 1 ] && ok "CoreDNS Running" || bad "CoreDNS not Running"

check "bootstrap-check Running" \
  "$(kubectl get pod bootstrap-check -o jsonpath='{.status.phase}' 2>/dev/null)" "Running"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 2..."
echo "ℹ️  the cluster stays up (that was the point). To re-practice,"
echo "   simply run 'bash lab.sh setup' again: it resets and you redo it."
rm -f /tmp/.retake-r2-setup || true
echo "✅ Drill 2 cleanup done."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
