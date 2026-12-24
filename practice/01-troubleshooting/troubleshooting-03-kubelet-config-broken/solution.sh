#!/usr/bin/env bash
# Scenario 03 solution.
# Diagnosis on the control plane:
#   k describe node <worker>   -> Ready Unknown, "Kubelet stopped posting"
# On the worker (ssh):
#   systemctl status kubelet   -> activating (auto-restart) = crash loop
#   journalctl -u kubelet | tail -30
#     -> "failed to load Kubelet config ... ca-wrong.crt: no such file"
# The named path IS the fix surface: /var/lib/kubelet/config.yaml.
set -euo pipefail

WORKER=$(cat /tmp/.broken-kubelet-node)

ssh -o StrictHostKeyChecking=no "$WORKER" '
  sed -i "s|clientCAFile: .*|clientCAFile: /etc/kubernetes/pki/ca.crt|" /var/lib/kubelet/config.yaml
  systemctl restart kubelet
  systemctl is-active kubelet
'

echo "waiting for the node to report Ready (~30s)..."
for i in $(seq 1 12); do
  STATE=$(kubectl get node "$WORKER" --no-headers | awk '{print $2}')
  [ "$STATE" = "Ready" ] && break
  sleep 5
done
kubectl get nodes
echo "done; run: bash lab.sh verify"
