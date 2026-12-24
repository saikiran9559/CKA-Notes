#!/usr/bin/env bash
# Q6 solution.
# Exam path:
#   1. imperative RBAC (fastest, no YAML needed)
#   2. pod with serviceAccountName (one field added to run-generated YAML)
#   3. docs search "access api from pod" for the curl recipe
# Trap: RoleBinding subject needs the NAMESPACED SA notation
# project-swan:secret-reader; forgetting the prefix binds a SA in
# default and auth can-i then says no.
set -euo pipefail

kubectl -n project-swan create sa secret-reader \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n project-swan create role secret-reader \
  --verb=get --verb=list --resource=secrets \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n project-swan create rolebinding secret-reader \
  --role=secret-reader \
  --serviceaccount=project-swan:secret-reader \
  --dry-run=client -o yaml | kubectl apply -f -

# quick self-check before touching the pod (saves minutes if wrong):
kubectl auth can-i list secrets -n project-swan \
  --as=system:serviceaccount:project-swan:secret-reader

kubectl -n project-swan run api-contact --image=nginx:1-alpine \
  --dry-run=client -o yaml \
  | sed '/^spec:/a\  serviceAccountName: secret-reader' \
  | kubectl apply -f -

kubectl -n project-swan wait --for=condition=Ready pod/api-contact --timeout=120s

# query the API from inside: token + in-cluster service DNS name.
# -k skips server cert verification; using --cacert on the mounted CA
# is the cleaner variant shown in the docs.
kubectl -n project-swan exec api-contact -- sh -c \
  'TOKEN=$(cat /var/run/secrets/kubernetes.io/serviceaccount/token); \
   curl -s -k https://kubernetes.default.svc.cluster.local/api/v1/namespaces/project-swan/secrets \
   -H "Authorization: Bearer $TOKEN"' > /opt/course/6/result.json

head -5 /opt/course/6/result.json
echo "done; run: bash lab.sh verify"
