#!/usr/bin/env bash
# Drill 3 solution.
# The join trust model, one line each:
#   token                        -> node authenticates TO the cluster
#   discovery-token-ca-cert-hash -> node verifies it joined the RIGHT
#                                   cluster (pins the CA public key)
# kubeadm token create --print-join-command assembles all of it; the
# join itself is a single command run as root ON THE WORKER.
set -euo pipefail

SSH="ssh -o StrictHostKeyChecking=no node01"

# 1. build and record the join command on the controlplane
kubeadm token create --ttl 2h --print-join-command \
  > /opt/course/r3/join-command.sh
cat /opt/course/r3/join-command.sh

# 2. run it on node01 (a defensive reset first clears half-join debris)
$SSH "kubeadm reset -f >/dev/null 2>&1 || true; $(cat /opt/course/r3/join-command.sh)"

# 3. wait for Ready (CNI pods must start on the fresh member)
echo "waiting for node01 Ready..."
kubectl wait --for=condition=Ready node/node01 --timeout=180s

# 4. prove scheduling works there
kubectl run rejoin-check --image=nginx:1-alpine \
  --overrides='{"spec":{"nodeSelector":{"kubernetes.io/hostname":"node01"}}}'
kubectl wait --for=condition=Ready pod/rejoin-check --timeout=120s
kubectl get pod rejoin-check -o wide
echo "done; run: bash lab.sh verify"
