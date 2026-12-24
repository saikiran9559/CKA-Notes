#!/usr/bin/env bash
# Q4 solution.
# Diagnosis path:
#   k -n project-size get pods                 # Pending, 0 restarts
#   k -n project-size describe pod <pod>
#     -> Events: FailedScheduling ... Insufficient cpu
#   k get node node01 -o jsonpath='{.status.allocatable.cpu}'
#     -> ~1-2 CPUs; the pod requested 64. Pending forever is the
#        scheduler politely saying "never".
# Fix = right-size. Note the units: 100m = 0.1 CPU; "64" = 64 CPUs.
set -euo pipefail

POD=$(kubectl -n project-size get pods -l app=cruncher -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-size describe pod "$POD" | grep 'Insufficient cpu' | head -1 \
  > /opt/course/4/reason.txt
cat /opt/course/4/reason.txt

kubectl -n project-size set resources deploy cruncher \
  --requests=cpu=100m,memory=128Mi \
  --limits=cpu=500m,memory=256Mi

kubectl -n project-size rollout status deploy/cruncher --timeout=120s
kubectl -n project-size get pods
echo "done; run: bash lab.sh verify"
