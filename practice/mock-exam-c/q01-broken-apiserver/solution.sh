#!/usr/bin/env bash
# Q1 solution.
# Diagnosis path (kubectl is useless, so go below it):
#   crictl ps -a | grep apiserver
#     -> container keeps exiting a few seconds after creation
#   crictl logs <container-id>  (or the file fallback:)
#   cat /var/log/pods/kube-system_kube-apiserver*/kube-apiserver/*.log | tail
#     -> last line: Error: unknown flag: --authorization-modus
#   grep modus /etc/kubernetes/manifests/kube-apiserver.yaml
# Mechanism: static pod; kubelet restarts it on every manifest save,
# so the fix is edit + wait, no systemctl involved.
set -euo pipefail

MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml

# 2. record the faulty line
grep 'authorization-modus' "$MANIFEST" > /opt/course/1/fault.txt
cat /opt/course/1/fault.txt

# 3. fix the typo
sed -i 's|--authorization-modus=|--authorization-mode=|' "$MANIFEST"

# 4. wait for the kubelet to bring the apiserver back
echo "waiting for the apiserver (can take ~60s)..."
for i in $(seq 1 40); do
  timeout 5 kubectl get nodes >/dev/null 2>&1 && break
  sleep 3
done

kubectl get nodes
kubectl -n kube-system get pods | grep kube-apiserver
echo "done; run: bash lab.sh verify"
