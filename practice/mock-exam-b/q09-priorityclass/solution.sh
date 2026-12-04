#!/usr/bin/env bash
# Q9 solution.
# Semantics worth knowing for the exam:
#   - PriorityClass is CLUSTER-scoped; value is what the scheduler
#     compares, and the admission controller copies it into
#     pod.spec.priority at creation time (pods never update in place)
#   - globalDefault: true would apply it to every new pod without a
#     class; the task explicitly forbids that
#   - preemption: when no node fits, the scheduler may evict pods of
#     LOWER priority to make room (preemptionPolicy default
#     PreemptLowerPriority)
set -euo pipefail

# 1. highest non-system class
kubectl get pc
HIGH=$(kubectl get pc -o jsonpath='{range .items[*]}{.metadata.name} {.value}{"\n"}{end}' \
  | grep -v '^system-' | sort -k2 -n | tail -1)
echo "$HIGH" > /opt/course/9/current-highest.txt
HVAL=$(echo "$HIGH" | awk '{print $2}')

# 2. the new class, 1000 above
kubectl apply -f - <<EOF
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: power-critical
value: $((HVAL + 1000))
globalDefault: false
description: "Critical API tier of project-power."
EOF

# 3. wire it into the deployment (template change -> rollout)
kubectl -n project-power patch deploy api --type merge \
  -p '{"spec":{"template":{"spec":{"priorityClassName":"power-critical"}}}}'
kubectl rollout status -n project-power deploy/api --timeout=120s

kubectl get pods -n project-power -o custom-columns=NAME:.metadata.name,PRIORITY:.spec.priority
echo "done; run: bash lab.sh verify"
