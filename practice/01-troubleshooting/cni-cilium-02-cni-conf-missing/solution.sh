#!/usr/bin/env bash
# Scenario 02 solution.
# Diagnosis chain:
#   k describe po victim -n cnifix
#     -> FailedCreatePodSandBox: ... no CNI configuration file in
#        /etc/cni/net.d ... (containerd cannot wire a network)
#   k describe node $(hostname) | grep -A2 Ready
#     -> "container runtime network not ready ... cni plugin not
#        initialized" (same root cause, node-level wording)
#   ls /etc/cni/net.d/   -> empty. Cilium PODS are fine; only the
#   node-local config file is gone. Two honest repairs:
set -euo pipefail

# Repair A: restart the cilium agent on this node; it rewrites its
# CNI conf at startup (the generic fix when no backup exists):
kubectl -n kube-system delete po -l k8s-app=cilium \
  --field-selector spec.nodeName="$(hostname)" --wait=false
# (Repair B, if you found the backup: sudo cp /tmp/.cni-backup/* /etc/cni/net.d/)

echo "waiting for the agent to come back and rewrite the conf..."
kubectl -n kube-system rollout status ds/cilium --timeout=180s
ls /etc/cni/net.d/

# containerd rechecks the CNI dir ~once a minute; then the node
# flips Ready and the stuck sandbox gets created
echo "waiting for the node and the victim pod (up to ~2 min)..."
for i in $(seq 1 24); do
  R=$(kubectl get po victim -n cnifix -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null || true)
  [ "$R" = "true" ] && break
  sleep 5
done
kubectl get node "$(hostname)"
kubectl get po victim -n cnifix
echo "done; run: bash lab.sh verify"
