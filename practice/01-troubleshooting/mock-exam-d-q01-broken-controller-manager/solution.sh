#!/usr/bin/env bash
# Q1 solution.
# Diagnosis path:
#   k -n project-factory get deploy,rs,pods
#     -> deployment exists, DESIRED 2, but NO replicaset, NO pods.
#        The RS controller lives in the controller-manager: that is
#        the component (scheduler would only matter if pods existed
#        but stayed Pending).
#   k -n kube-system get pods | grep controller
#     -> kube-controller-manager-controlplane CrashLoopBackOff
#   k -n kube-system logs kube-controller-manager-controlplane | tail
#     -> "stat /etc/kubernetes/controller-manager-prod.conf: no such
#         file or directory"
#   grep conf /etc/kubernetes/manifests/kube-controller-manager.yaml
#     -> --kubeconfig, --authentication-kubeconfig AND
#        --authorization-kubeconfig all carry the bad path; fixing
#        only one keeps it crashing, which is the planted trap.
set -euo pipefail

echo "kube-controller-manager" > /opt/course/1/component.txt

sed -i 's|/etc/kubernetes/controller-manager-prod.conf|/etc/kubernetes/controller-manager.conf|g' \
  /etc/kubernetes/manifests/kube-controller-manager.yaml

echo "waiting for the controller-manager to come back..."
for i in $(seq 1 30); do
  kubectl -n kube-system get pods 2>/dev/null | grep kube-controller-manager | grep -q '1/1' && break
  sleep 3
done

# the moment the controllers run, the deployment catches up on its own
kubectl -n project-factory rollout status deploy/conveyor --timeout=120s
kubectl -n project-factory get deploy,rs,pods
echo "done; run: bash lab.sh verify"
