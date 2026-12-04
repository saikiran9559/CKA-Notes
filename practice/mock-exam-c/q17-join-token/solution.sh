#!/usr/bin/env bash
# Q17 solution.
# Two halves of worker-join trust:
#   token            -> lets the NEW NODE authenticate to the cluster
#   ca-cert-hash     -> lets the new node verify it talks to the RIGHT
#                       cluster (pins the CA public key, sha256)
# kubeadm prints both, and the openssl recipe recomputes the hash
# independently; matching digests prove the join command is genuine.
set -euo pipefail

# 1. token + complete join command in one step
kubeadm token create --ttl 2h --print-join-command \
  > /opt/course/17/join-command.sh
cat /opt/course/17/join-command.sh
kubeadm token list

# 2. recompute the CA hash by hand (recipe from the kubeadm join docs)
openssl x509 -pubkey -in /etc/kubernetes/pki/ca.crt \
  | openssl rsa -pubin -outform der 2>/dev/null \
  | openssl dgst -sha256 -hex | sed 's/^.* //' \
  > /opt/course/17/ca-hash.txt
cat /opt/course/17/ca-hash.txt

echo "compare: the digest must appear after sha256: in the join command"
echo "done; run: bash lab.sh verify"
