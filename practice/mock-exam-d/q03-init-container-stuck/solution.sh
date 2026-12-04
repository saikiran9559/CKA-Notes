#!/usr/bin/env bash
# Q3 solution.
# Diagnosis path:
#   k -n project-boot get pods                  # webapp-xxx Init:0/1
#   k -n project-boot describe pod <pod>        # init: wait-for-config
#   k -n project-boot logs <pod> -c wait-for-config
#     -> "waiting for config-service.project-boot.svc.cluster.local
#         to resolve..." in a loop
#   k -n project-boot get svc                   # ...and no such Service
# Init containers run to completion BEFORE app containers start;
# a looping init holds the pod in Init:0/1 forever. The fix is the
# missing dependency, never the init container itself.
set -euo pipefail

kubectl -n project-boot expose deployment config-api \
  --name=config-service --port=80

# the init loop polls every 2s; the pod frees itself
kubectl -n project-boot rollout status deploy/webapp --timeout=120s

kubectl -n project-boot get pods
POD=$(kubectl -n project-boot get pods -l app=webapp -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-boot logs "$POD" -c wait-for-config | tail -2
echo "done; run: bash lab.sh verify"
