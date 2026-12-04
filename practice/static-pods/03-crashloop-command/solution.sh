#!/usr/bin/env bash
# Scenario 03 solution.
# Diagnosis (pod is VISIBLE, so the normal toolkit applies):
#   k describe po worker-static-<node>
#     -> Last State: Terminated, Exit Code: 2, and the Command shows
#        'echo starting worker; exit 2'
#   k logs worker-static-<node> -p
#     -> "starting worker": it ran, printed, exited; the command IS
#        the bug, nothing deeper.
# Fix surface: THE FILE. kubectl edit on a mirror pod is refused;
# static pods are owned by the kubelet, the manifest is the API.
set -euo pipefail

sudo sed -i 's|command: .*|command: ["sh", "-c", "sleep 3600"]|' \
  /etc/kubernetes/manifests/worker-static.yaml

# kubelet notices the file change and recreates the container
echo "waiting for the restart..."
sleep 10
kubectl get po "worker-static-$(hostname)"
echo "done; run: bash lab.sh verify"
