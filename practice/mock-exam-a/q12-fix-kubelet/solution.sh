#!/usr/bin/env bash
# Q12 solution.
# Diagnosis path on node01 (ssh node01):
#   systemctl status kubelet
#     -> activating (auto-restart), Main PID exited, status=203/EXEC
#        203/EXEC = systemd cannot execute the configured binary
#   journalctl -u kubelet | tail
#     -> "Failed to locate executable /usr/local/bin/kubelet: No such file"
#   which kubelet          -> /usr/bin/kubelet  (the REAL path)
#   systemctl cat kubelet  -> shows the drop-in 10-kubeadm.conf whose
#                             ExecStart points at the wrong path
# Fix: correct the path, daemon-reload (unit files are cached!),
# restart, wait for Ready.
set -euo pipefail

SSH="ssh -o StrictHostKeyChecking=no node01"

CONF=$($SSH 'ls /usr/lib/systemd/system/kubelet.service.d/10-kubeadm.conf 2>/dev/null || ls /etc/systemd/system/kubelet.service.d/10-kubeadm.conf')

$SSH "sed -i 's|/usr/local/bin/kubelet|/usr/bin/kubelet|g' $CONF"
# daemon-reload is mandatory after editing unit files; restart alone
# would re-run the OLD cached ExecStart
$SSH 'systemctl daemon-reload && systemctl restart kubelet && systemctl is-active kubelet'

echo "waiting for node01 Ready..."
kubectl wait --for=condition=Ready node/node01 --timeout=120s

# step 2: prove scheduling works again
kubectl run success --image=nginx:1-alpine
kubectl wait --for=condition=Ready pod/success --timeout=120s
kubectl get pod success -o wide

echo "done; run: bash lab.sh verify"
