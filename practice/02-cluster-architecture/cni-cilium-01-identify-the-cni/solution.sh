#!/usr/bin/env bash
# Scenario 01 solution.
# The CNI's fingerprints, in lookup order:
#   /etc/cni/net.d/   -> the CONFIG (names the plugin, lowest number wins)
#   /opt/cni/bin/     -> the BINARIES
#   k get ds -n kube-system -> the agent (cilium runs as a DaemonSet;
#   the cilium-envoy ds is its proxy sidecar, not the CNI itself)
set -euo pipefail

ls /etc/cni/net.d/                      # e.g. 05-cilium.conflist
echo "cilium" > /root/cni-name.txt

CONF=$(ls /etc/cni/net.d/*cilium* | head -1)
echo "$CONF" > /root/cni-conf.txt
cat "$CONF" | head -5                   # "name": "cilium", "type": "cilium-cni"

# the node object's pod range (kubeadm hands each node a slice)
kubectl get node "$(hostname)" -o jsonpath='{.spec.podCIDR}' > /root/pod-cidr.txt

# agent readiness straight off the DaemonSet status
kubectl get ds cilium -n kube-system -o jsonpath='{.status.numberReady}' > /root/agents.txt

for f in cni-name cni-conf pod-cidr agents; do echo "--- $f.txt"; cat /root/$f.txt; echo; done
echo "done; run: bash lab.sh verify"
