#!/usr/bin/env bash
# Q1 solution (docs-faithful, v1.34 "Upgrading kubeadm clusters").
# Order that matters:
#   controlplane: kubeadm pkg -> upgrade plan -> upgrade apply vX.Y.Z
#                 -> drain -> kubelet+kubectl pkgs -> daemon-reload
#                 -> restart kubelet -> uncordon
#   node01:       kubeadm pkg -> kubeadm upgrade node (NO version arg,
#                 NO plan) -> drain (run on controlplane!) -> kubelet
#                 +kubectl pkgs -> daemon-reload -> restart -> uncordon
# Rules encoded here: one minor at a time; upgrade apply only on the
# first controlplane; workers always use 'kubeadm upgrade node'.
set -euo pipefail

T=$(cat /opt/course/1/target-version)        # e.g. 1.34.3
PKG="${T}-*"                                  # apt version pattern

############ controlplane ############
apt-mark unhold kubeadm || true
apt-get update -qq
apt-get install -y --allow-change-held-packages kubeadm="${PKG}"
apt-mark hold kubeadm
kubeadm version

kubeadm upgrade plan
kubeadm upgrade apply "v${T}" -y

kubectl drain controlplane --ignore-daemonsets --delete-emptydir-data || true
apt-mark unhold kubelet kubectl || true
apt-get install -y --allow-change-held-packages kubelet="${PKG}" kubectl="${PKG}"
apt-mark hold kubelet kubectl
systemctl daemon-reload
systemctl restart kubelet
kubectl uncordon controlplane

############ node01 ############
SSH="ssh -o StrictHostKeyChecking=no node01"
$SSH "apt-mark unhold kubeadm || true; apt-get update -qq; \
      apt-get install -y --allow-change-held-packages kubeadm='${PKG}'; \
      apt-mark hold kubeadm; \
      kubeadm upgrade node"

# drain runs where kubectl has admin credentials: the controlplane
kubectl drain node01 --ignore-daemonsets --delete-emptydir-data || true

$SSH "apt-mark unhold kubelet kubectl || true; \
      apt-get install -y --allow-change-held-packages kubelet='${PKG}' kubectl='${PKG}'; \
      apt-mark hold kubelet kubectl; \
      systemctl daemon-reload; systemctl restart kubelet"

kubectl uncordon node01

echo "waiting for both nodes to settle..."
kubectl wait --for=condition=Ready node/controlplane node/node01 --timeout=180s
kubectl get nodes
echo "done; run: bash lab.sh verify"
