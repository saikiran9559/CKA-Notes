#!/usr/bin/env bash
# Drill 3-2 solution.
# Diagnosis path:
#   kubectl get pods -n payments-api        -> ContainerCreating, 0/1
#   kubectl logs                            -> useless: no container yet.
#     ContainerCreating means the SANDBOX cannot finish; the answer is
#     always in EVENTS, never in logs.
#   kubectl describe pod <pod> -n payments-api | tail
#     -> Warning FailedMount: MountVolume.SetUp failed for volume
#        "creds": secret "api-key" not found
#   kubectl get secrets -n payments-api     -> api-keys exists (plural!)
# One letter. The fix goes in the DEPLOYMENT, because the secret is
# the source of truth; creating a duplicate secret would "work" and
# leave two credential copies drifting apart. Classic wrong fix.
set -euo pipefail

kubectl describe pod -n payments-api -l app=api | grep -A3 'FailedMount' || true

echo "api-key" > /root/r3-2-missing.txt

kubectl patch deploy api -n payments-api --type=json -p '[
  {"op":"replace","path":"/spec/template/spec/volumes/0/secret/secretName","value":"api-keys"}]'

kubectl rollout status deploy/api -n payments-api --timeout=120s
echo "done; run: bash lab.sh verify"
