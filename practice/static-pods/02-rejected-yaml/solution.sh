#!/usr/bin/env bash
# Scenario 02 solution.
# Diagnosis path:
#   kubectl get po                 -> nothing (not even Pending)
#   ls /etc/kubernetes/manifests/  -> file IS there, right place
#   journalctl -u kubelet --no-pager | grep -i cache
#     -> "could not process manifest ... cannot unmarshal string
#         into ... ContainerPort" (wording varies by version)
#   k apply --dry-run=server -f <file> names the field precisely:
#     spec.containers[0].ports[0].containerPort: invalid type
# Fix: the quotes made 6379 a STRING; ports are integers.
set -euo pipefail

sudo sed -i 's/containerPort: "6379"/containerPort: 6379/' /etc/kubernetes/manifests/cache-static.yaml

# prove the file is now valid, then let the kubelet pick it up
kubectl apply --dry-run=server -f /etc/kubernetes/manifests/cache-static.yaml
sleep 8
kubectl get po "cache-static-$(hostname)"
echo "done; run: bash lab.sh verify"
