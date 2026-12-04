#!/usr/bin/env bash
# Q16 solution.
# Diagnosis path:
#   k -n project-radar logs deploy/radar | tail -2
#     -> nodes is forbidden: User "system:serviceaccount:project-radar:radar"
#        cannot list resource "nodes" ... at the cluster scope
# "at the cluster scope" is the tell: nodes are cluster-scoped, so a
# namespaced Role can never fix this; it must be ClusterRole +
# ClusterRoleBinding. Least privilege matters: binding cluster-admin
# silences the error too, and fails the verifier's negative checks.
set -euo pipefail

kubectl create clusterrole node-reader \
  --verb=get,list,watch --resource=nodes \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create clusterrolebinding radar-node-reader \
  --clusterrole=node-reader \
  --serviceaccount=project-radar:radar \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl auth can-i list nodes \
  --as=system:serviceaccount:project-radar:radar \
  | tee /opt/course/16/can-i.txt

# negative self-checks, the same ones the verifier runs:
kubectl auth can-i delete nodes --as=system:serviceaccount:project-radar:radar || true
kubectl auth can-i get secrets -A --as=system:serviceaccount:project-radar:radar || true

echo "done; run: bash lab.sh verify"
