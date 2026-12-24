#!/usr/bin/env bash
# Drill 3-1 solution.
# Method: run the failing command, fix EXACTLY what the error names,
# rerun. Never try to spot every fault by reading YAML.
#   Run 1: "unable to read certificate-authority .../ca-wrong.crt:
#           no such file or directory"
#     -> the CA path is wrong; the real CA is /etc/kubernetes/pki/ca.crt
#   Run 2: "dial tcp ...:6553: connect: connection refused"
#     -> wrong port; kubectl config view (default config) shows the
#        apiserver really listens on 6443
#   Run 3: node list. Done.
# kubectl config set-* edits the file in place without YAML surgery.
set -euo pipefail

CFG=/root/exam-config.yaml

kubectl --kubeconfig $CFG get nodes 2>&1 | head -2 || true

# fix 1: point the CA at the real file (set-cluster rewrites the field)
CLUSTER=$(kubectl --kubeconfig $CFG config view -o jsonpath='{.clusters[0].name}')
kubectl --kubeconfig $CFG config set-cluster "$CLUSTER" \
  --certificate-authority=/etc/kubernetes/pki/ca.crt

kubectl --kubeconfig $CFG get nodes 2>&1 | head -2 || true

# fix 2: correct the port; take the real URL from the working config
REAL=$(kubectl config view -o jsonpath='{.clusters[0].cluster.server}')
kubectl --kubeconfig $CFG config set-cluster "$CLUSTER" --server="$REAL"

kubectl --kubeconfig $CFG get nodes
echo "done; run: bash lab.sh verify"
