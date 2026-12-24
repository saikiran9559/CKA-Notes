#!/usr/bin/env bash
# Drill 6 solution.
# Reading an OOM kill:
#   restarts climbing + CLEAN logs = suspect the kernel, not the app
#   lastState.terminated: reason OOMKilled, exitCode 137 (128+SIGKILL)
#   the CURRENT state says Running; the EVIDENCE is in lastState
# Fix philosophy: a 200MB working set needs requests that admit it
# honestly (scheduler math) and a limit above its real peak. Deleting
# the limits also "works" but removes the protection; graded as wrong.
set -euo pipefail

POD=$(kubectl get pods -n project-mem -l app=cache-warmer -o jsonpath='{.items[0].metadata.name}')

kubectl get pod "$POD" -n project-mem \
  -o jsonpath='{.status.containerStatuses[0].lastState.terminated.reason}' \
  > /opt/course/r6/reason.txt
kubectl get pod "$POD" -n project-mem \
  -o jsonpath='{.status.containerStatuses[0].lastState.terminated.exitCode}' \
  > /opt/course/r6/exit-code.txt
cat /opt/course/r6/reason.txt; echo; cat /opt/course/r6/exit-code.txt; echo

# set resources preserves fields not mentioned per resource type;
# we re-state cpu anyway to be explicit and safe
kubectl -n project-mem set resources deploy cache-warmer \
  --requests=cpu=50m,memory=256Mi \
  --limits=cpu=200m,memory=512Mi

kubectl rollout status -n project-mem deploy/cache-warmer --timeout=120s
kubectl get pods -n project-mem
echo "done; run: bash lab.sh verify"
