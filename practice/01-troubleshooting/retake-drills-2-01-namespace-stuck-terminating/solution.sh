#!/usr/bin/env bash
# Drill 2-1 solution.
# Diagnosis path:
#   kubectl get ns old-app -o yaml
#     -> status.conditions: NamespaceContentRemaining /
#        SomeFinalizersRemain name the leftover TYPE directly
#   kubectl api-resources --verbs=list --namespaced -o name \
#     | xargs -n1 -I{} kubectl get {} -n old-app --ignore-not-found
#     -> configmap release-lock is the only survivor
#   kubectl get cm release-lock -n old-app -o yaml
#     -> metadata.finalizers: [example.com/release-guard] and a
#        deletionTimestamp: delete already ran, the finalizer's
#        controller no longer exists, so it waits forever
# The namespace's own `kubernetes` finalizer just mirrors this;
# force-finalizing the NAMESPACE would orphan the object instead of
# fixing it. Clear the finalizer on the RESOURCE.
set -euo pipefail

kubectl get ns old-app -o yaml | sed -n '/conditions:/,/phase:/p'

echo "configmap/release-lock" > /root/r2-1-blocker.txt

# clearing the finalizer releases the pending delete immediately
kubectl patch configmap release-lock -n old-app --type=merge \
  -p '{"metadata":{"finalizers":null}}'

# namespace controller finishes within seconds
for _ in $(seq 1 15); do
  kubectl get ns old-app >/dev/null 2>&1 || break
  sleep 2
done
kubectl get ns old-app 2>&1 || echo "namespace gone"
echo "done; run: bash lab.sh verify"
