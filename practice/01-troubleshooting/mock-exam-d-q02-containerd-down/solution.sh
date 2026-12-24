#!/usr/bin/env bash
# Q2 solution.
# Diagnosis path on node01 (ssh node01):
#   systemctl status kubelet        -> active (running)! not the usual fix
#   journalctl -u kubelet | tail    -> repeated CRI errors:
#     "failed to connect: ... /run/containerd/containerd.sock:
#      connect: connection refused" / "container runtime is down"
#   crictl ps                       -> cannot connect, same socket
#   systemctl status containerd     -> inactive (dead), and DISABLED
# Layer model: kubelet (agent) -> CRI -> containerd (runtime).
# A dead runtime takes the node NotReady while the kubelet stays up.
set -euo pipefail

SSH="ssh -o StrictHostKeyChecking=no node01"

echo "containerd" > /opt/course/2/failing-service.txt

# fix now AND after reboots
$SSH 'systemctl enable --now containerd && systemctl is-active containerd && systemctl is-enabled containerd'

echo "waiting for node01 Ready..."
kubectl wait --for=condition=Ready node/node01 --timeout=180s

kubectl run runtime-check --image=nginx:1-alpine
kubectl wait --for=condition=Ready pod/runtime-check --timeout=120s
kubectl get pod runtime-check -o wide

echo "done; run: bash lab.sh verify"
