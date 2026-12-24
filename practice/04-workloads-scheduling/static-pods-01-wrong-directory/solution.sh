#!/usr/bin/env bash
# Scenario 01 solution.
# Diagnosis: pod absent + kubelet journal SILENT about it = the
# kubelet never saw the file. Two facts to collect:
#   grep staticPodPath /var/lib/kubelet/config.yaml   -> /etc/kubernetes/manifests
#   find /etc -name web-static.yaml                   -> /etc/kubernetes/manifest/ (no s!)
set -euo pipefail

grep staticPodPath /var/lib/kubelet/config.yaml
sudo mv /etc/kubernetes/manifest/web-static.yaml /etc/kubernetes/manifests/

# kubelet scans the dir every few seconds; the mirror pod appears
sleep 8
kubectl get po "web-static-$(hostname)"
echo "done; run: bash lab.sh verify"
