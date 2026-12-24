#!/usr/bin/env bash
# Drill 2-3 solution.
# The repeatable method for ANY apiserver flag change:
#   1. cp the manifest to /tmp (your own rollback)
#   2. edit /etc/kubernetes/manifests/kube-apiserver.yaml
#   3. the kubelet notices the file change and restarts the pod;
#      kubectl is DEAD for 20-60s. Do not panic-edit again.
#   4. watch the comeback runtime-side: crictl ps -a | grep apiserver
#      (a crash-looping container + crictl logs <id> = your typo)
# Trap: --enable-admission-plugins is ONE comma-separated value;
# writing only NamespaceAutoProvision would DISABLE NodeRestriction.
set -euo pipefail

cp /etc/kubernetes/manifests/kube-apiserver.yaml /tmp/kube-apiserver.my-backup.yaml

sed -i 's/--enable-admission-plugins=NodeRestriction/--enable-admission-plugins=NodeRestriction,NamespaceAutoProvision/' \
  /etc/kubernetes/manifests/kube-apiserver.yaml

echo "waiting for the apiserver to come back..."
for _ in $(seq 1 45); do
  [ "$(kubectl get --raw /readyz 2>/dev/null)" = "ok" ] && break
  sleep 4
done
kubectl get --raw /readyz && echo " <- apiserver is back"

# the proof: no `kubectl create ns` anywhere
kubectl create deployment auto-web --image=nginx:1.27 --replicas=1 -n auto-team
kubectl rollout status deploy/auto-web -n auto-team --timeout=120s
kubectl get ns auto-team   # created by the admission plugin, not by us

echo "done; run: bash lab.sh verify"
