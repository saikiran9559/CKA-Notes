#!/usr/bin/env bash
# Q15 solution.
# kubelet configuration on kubeadm nodes is a FILE
# (/var/lib/kubelet/config.yaml, kind KubeletConfiguration), passed
# via --config. maxPods defaults to 110 and is usually ABSENT from
# the file, so the fix is appending the line, then restarting the
# kubelet. daemon-reload is NOT needed (that is only for changed
# systemd unit files); restart re-reads the config file.
set -euo pipefail

SSH="ssh -o StrictHostKeyChecking=no node01"

# 1. the current value from the API
kubectl get node node01 -o jsonpath='{.status.capacity.pods}' \
  > /opt/course/15/old-max-pods.txt
cat /opt/course/15/old-max-pods.txt; echo

# 2. set maxPods in the config file (replace if present, else append)
$SSH 'grep -q "^maxPods:" /var/lib/kubelet/config.yaml \
  && sed -i "s/^maxPods:.*/maxPods: 40/" /var/lib/kubelet/config.yaml \
  || echo "maxPods: 40" >> /var/lib/kubelet/config.yaml'
$SSH 'systemctl restart kubelet && systemctl is-active kubelet'

# 3. wait for the node to re-report its capacity
echo "waiting for node01 to report 40..."
for i in $(seq 1 20); do
  [ "$(kubectl get node node01 -o jsonpath='{.status.capacity.pods}')" = "40" ] && break
  sleep 3
done

kubectl get node node01 -o jsonpath='capacity: {.status.capacity.pods}, allocatable: {.status.allocatable.pods}{"\n"}'
echo "done; run: bash lab.sh verify"
