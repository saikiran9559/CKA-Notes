#!/usr/bin/env bash
# Q11 solution.
# Diagnosis path:
#   k -n project-release get pods          # mixed Running + ImagePullBackOff
#   k -n project-release describe deploy orders | grep -i image
#     -> the currently configured (broken) image
#   k -n project-release rollout history deploy orders
#     -> two revisions; rev 2 is the broken one
# Why some pods still Run: RollingUpdate default maxUnavailable 25%
# kept most old pods alive while the new ReplicaSet failed to pull.
set -euo pipefail

# 1. record the failing image straight from the deployment spec
kubectl -n project-release get deploy orders \
  -o jsonpath='{.spec.template.spec.containers[0].image}' \
  > /opt/course/11/bad-image.txt
cat /opt/course/11/bad-image.txt; echo

# 2. back to the previous revision
kubectl -n project-release rollout undo deploy orders
kubectl -n project-release rollout status deploy orders --timeout=120s

# 3. harden the strategy (applies to FUTURE rollouts)
kubectl -n project-release patch deploy orders --type merge -p '
spec:
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
'
kubectl -n project-release rollout status deploy orders --timeout=120s

kubectl -n project-release get deploy orders -o wide
kubectl -n project-release get pods
echo "done; run: bash lab.sh verify"
