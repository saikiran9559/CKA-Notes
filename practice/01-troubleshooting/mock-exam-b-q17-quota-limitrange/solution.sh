#!/usr/bin/env bash
# Q17 solution.
# Diagnosis path:
#   k -n project-limited get deploy,rs,pods   # deploy 0/3, rs DESIRED 3 CURRENT 0, no pods
#   k -n project-limited describe rs          # Events: FailedCreate
#     "forbidden: failed quota: limited-quota: must specify
#      limits.cpu for: worker; limits.memory; requests.cpu; requests.memory"
# Mechanism: a ResourceQuota on requests/limits turns those fields
# MANDATORY at admission. The pods are rejected before scheduling,
# which is why nothing is Pending. A LimitRange injects defaults so
# admission passes without editing any workload.
set -euo pipefail

# 1. capture the reason from the ReplicaSet events
kubectl -n project-limited describe rs \
  | grep -m1 'failed quota\|must specify' > /opt/course/17/reason.txt \
  || kubectl -n project-limited get events \
       | grep -m1 'FailedCreate' > /opt/course/17/reason.txt
cat /opt/course/17/reason.txt

# 2. the LimitRange with defaults
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: LimitRange
metadata:
  name: lr-defaults
  namespace: project-limited
spec:
  limits:
  - type: Container
    defaultRequest:            # injected into .resources.requests
      cpu: 100m
      memory: 64Mi
    default:                   # injected into .resources.limits
      cpu: 200m
      memory: 128Mi
EOF

# 3. force an instant retry WITHOUT editing the deployment: delete
# the stuck ReplicaSet; the deployment controller recreates it and
# the new pods pass admission with the injected defaults
kubectl -n project-limited delete rs -l app=worker
kubectl rollout status -n project-limited deploy/worker --timeout=120s

# 4. quota usage after the fix
kubectl -n project-limited describe quota limited-quota | tee /opt/course/17/quota-after.txt

kubectl -n project-limited get pods -o custom-columns=NAME:.metadata.name,CPU_REQ:.spec.containers[0].resources.requests.cpu
echo "done; run: bash lab.sh verify"
