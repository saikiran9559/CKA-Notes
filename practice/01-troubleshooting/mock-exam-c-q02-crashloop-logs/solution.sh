#!/usr/bin/env bash
# Q2 solution.
# Diagnosis path:
#   k -n project-pay get pods                 # CrashLoopBackOff, RESTARTS climbing
#   k -n project-pay logs deploy/payment      # stderr of the crashed attempt:
#     "FATAL: required env PAYMENT_GATEWAY_TOKEN is not set, refusing to start"
#   (if the container is mid-flight: add --previous for the last
#    terminated attempt; exit code 1 visible in k describe pod)
# The log line itself names the fix.
set -euo pipefail

POD=$(kubectl get pods -n project-pay -l app=payment -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-pay logs "$POD" 2>/dev/null | grep FATAL > /opt/course/2/fatal.txt \
  || kubectl -n project-pay logs "$POD" --previous 2>/dev/null | grep FATAL > /opt/course/2/fatal.txt
cat /opt/course/2/fatal.txt

# set env; template change rolls the deployment
kubectl -n project-pay set env deploy/payment PAYMENT_GATEWAY_TOKEN=tok-live-4242
kubectl rollout status -n project-pay deploy/payment --timeout=120s

kubectl get pods -n project-pay
echo "done; run: bash lab.sh verify"
