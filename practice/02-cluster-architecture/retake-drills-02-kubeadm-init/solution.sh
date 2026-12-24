#!/usr/bin/env bash
# Drill 2 solution.
# kubeadm init sequence worth having in muscle memory:
#   init (with CIDR) -> kubeconfig for your user -> CNI -> untaint
# The init OUTPUT is your checklist: it prints the mkdir/cp/chown
# block and the join command. Node NotReady before the CNI applies
# is normal, not an error.
set -euo pipefail

# 1. record, then run
mkdir -p /opt/course/r2
echo 'kubeadm init --pod-network-cidr=10.244.0.0/16' > /opt/course/r2/init-command.sh
swapoff -a || true
kubeadm init --pod-network-cidr=10.244.0.0/16

# 2. kubectl access exactly as the init output instructs
mkdir -p "$HOME/.kube"
cp -i /etc/kubernetes/admin.conf "$HOME/.kube/config" <<< "y" 2>/dev/null \
  || cp /etc/kubernetes/admin.conf "$HOME/.kube/config"
chown "$(id -u):$(id -g)" "$HOME/.kube/config"
export KUBECONFIG="$HOME/.kube/config"

# 3. CNI: flannel defaults to 10.244.0.0/16, matching our init flag
kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

echo "waiting for the node to turn Ready (CNI coming up)..."
NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
kubectl wait --for=condition=Ready "node/$NODE" --timeout=180s

# 4. single node must schedule workloads: drop the taint
kubectl taint node "$NODE" node-role.kubernetes.io/control-plane:NoSchedule- || true

# 5. the proof pod
kubectl run bootstrap-check --image=nginx:1-alpine
kubectl wait --for=condition=Ready pod/bootstrap-check --timeout=120s

kubectl get nodes
kubectl get pods -A | head -15
echo "done; run: bash lab.sh verify"
