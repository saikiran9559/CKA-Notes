#!/usr/bin/env bash
# Q14 solution.
# DaemonSet strategies:
#   RollingUpdate (default) -> replaces pods automatically,
#                              throttled by maxUnavailable/maxSurge
#   OnDelete                -> template changes are RECORDED but pods
#                              only update when manually deleted
# The planted DS uses OnDelete; setting a new image therefore does
# nothing visible, which is step 1's lesson (count stays 0).
set -euo pipefail

# 1. update the image under OnDelete and observe the freeze
kubectl -n project-agent set image ds/node-agent agent=busybox:1.37
sleep 15
NEW=$(kubectl get pods -n project-agent -l app=node-agent \
  -o jsonpath='{.items[*].spec.containers[0].image}' | tr ' ' '\n' | grep -c '1.37' || true)
echo "$NEW" > /opt/course/14/after-update.txt
echo "pods on the new image after update: $NEW (expected 0)"

# 2. switch to RollingUpdate with the dictated throttle
kubectl -n project-agent patch ds node-agent --type merge -p '
spec:
  updateStrategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 1
'

# 3. the controller now replaces stale pods by itself
kubectl -n project-agent rollout status ds/node-agent --timeout=180s
kubectl get pods -n project-agent -o jsonpath='{range .items[*]}{.metadata.name} {.spec.containers[0].image}{"\n"}{end}'
echo "done; run: bash lab.sh verify"
