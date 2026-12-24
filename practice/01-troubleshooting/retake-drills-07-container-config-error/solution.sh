#!/usr/bin/env bash
# Drill 7 solution.
# Status decoder worth memorizing:
#   ImagePullBackOff            -> the IMAGE cannot be fetched
#   CrashLoopBackOff            -> the PROCESS starts then dies
#   CreateContainerConfigError  -> a referenced ConfigMap/Secret (or
#                                  key) does not exist; no process ever ran
# The event names the exact object: that name IS the answer.
set -euo pipefail

POD=$(kubectl get pods -n project-bill -l app=billing -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-bill describe pod "$POD" | grep -io 'configmap "[^"]*" not found' | head -1
echo "billing-config" > /opt/course/r7/missing.txt

kubectl -n project-bill create configmap billing-config \
  --from-literal=CURRENCY=EUR --from-literal=ROUNDING=bankers

# no rollout: the kubelet retries creation on its own
echo "waiting for the kubelet to retry (~30s)..."
kubectl -n project-bill wait --for=condition=Available deploy/billing --timeout=120s

kubectl get pods -n project-bill
echo "done; run: bash lab.sh verify"
