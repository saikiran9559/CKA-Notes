#!/usr/bin/env bash
# Scenario 04 solution.
# Diagnosis: k describe po proxy-static-<node> -> Events:
#   Failed to pull image "nginx:1.27-nonexistent": not found
# The events QUOTE the exact bad string; compare against the task.
set -euo pipefail

sudo sed -i 's|image: nginx:1.27-nonexistent.*|image: nginx:1.27|' \
  /etc/kubernetes/manifests/proxy-static.yaml

echo "waiting for the kubelet to re-pull..."
sleep 15
kubectl get po "proxy-static-$(hostname)"
echo "done; run: bash lab.sh verify"
