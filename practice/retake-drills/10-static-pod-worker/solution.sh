#!/usr/bin/env bash
# Drill 10 solution.
# Static pod on a WORKER, three facts:
#   1. the directory is whatever the NODE's kubelet config says
#      (staticPodPath in /var/lib/kubelet/config.yaml), read not guessed
#   2. the API object is a MIRROR named <pod>-<node>, owned by the Node
#   3. kubectl delete only removes the mirror; the kubelet recreates
#      it from the FILE. Removing the file is the real delete.
set -euo pipefail

SSH="ssh -o StrictHostKeyChecking=no node01"

# 1. read the path from the node's own config
SPP=$($SSH 'grep staticPodPath /var/lib/kubelet/config.yaml' | awk '{print $2}')
echo "$SPP" > /opt/course/r10/path.txt
echo "staticPodPath on node01: $SPP"

# 2. write the manifest ON node01
$SSH "cat > ${SPP}/node-watchdog.yaml" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: node-watchdog
  namespace: default
spec:
  containers:
  - name: watchdog
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date >> /tmp/watchdog.log; sleep 30; done"]
EOF

# 3. wait for the mirror pod
for i in $(seq 1 30); do
  kubectl get pod node-watchdog-node01 >/dev/null 2>&1 && break
  sleep 2
done
kubectl wait --for=condition=Ready pod/node-watchdog-node01 --timeout=120s
kubectl get pod node-watchdog-node01 -o wide

# 4. the owner, then the self-healing demo
kubectl get pod node-watchdog-node01 \
  -o jsonpath='{.metadata.ownerReferences[0].kind}' > /opt/course/r10/owner.txt
echo; cat /opt/course/r10/owner.txt; echo

kubectl delete pod node-watchdog-node01
sleep 10
kubectl get pod node-watchdog-node01   # back, with a fresh UID
echo "done; run: bash lab.sh verify"
