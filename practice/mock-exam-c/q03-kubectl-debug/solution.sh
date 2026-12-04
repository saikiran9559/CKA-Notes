#!/usr/bin/env bash
# Q3 solution.
# Why this works: kubectl debug adds an EPHEMERAL CONTAINER to the
# live pod (no restart, no recreation; that is the whole point).
# --target=app shares the app container's PROCESS namespace, so
# /proc/1 inside the debugger IS the app's PID 1. Without --target
# you would see the debugger's own shell as PID 1.
# Limits worth knowing: ephemeral containers cannot be removed again
# and have no ports/probes; they are for inspection only.
set -euo pipefail

# non-interactive variant: run the command, then read its output
# from the ephemeral container's logs
kubectl -n project-shield debug secure-app \
  --image=busybox:1.36 --container=debugger --target=app \
  -- cat /proc/1/comm

# attach is async; wait for the ephemeral container to finish
sleep 5
kubectl -n project-shield logs secure-app -c debugger | tr -d '[:space:]' \
  > /opt/course/3/pid1.txt
cat /opt/course/3/pid1.txt; echo

kubectl -n project-shield get pod secure-app \
  -o jsonpath='{.status.ephemeralContainerStatuses[*].name}{"\n"}'
echo "done; run: bash lab.sh verify"
