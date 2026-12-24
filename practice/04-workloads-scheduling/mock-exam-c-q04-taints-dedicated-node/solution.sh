#!/usr/bin/env bash
# Q4 solution.
# The dedication pattern needs BOTH halves:
#   taint   -> keeps everyone else OFF node01 (repel)
#   nodeSelector -> keeps crunch ON node01 (attract)
# A toleration alone would merely ALLOW node01; the scheduler could
# still place crunch elsewhere (here: nowhere else, but on bigger
# clusters it matters, and the exam grades the full pattern).
set -euo pipefail

kubectl label node node01 team=analytics --overwrite
kubectl taint node node01 dedicated=analytics:NoSchedule --overwrite

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: crunch
  namespace: project-analytics
spec:
  replicas: 2
  selector:
    matchLabels: {app: crunch}
  template:
    metadata:
      labels: {app: crunch}
    spec:
      tolerations:
      - key: dedicated
        operator: Equal
        value: analytics
        effect: NoSchedule
      nodeSelector:
        team: analytics
      containers:
      - name: crunch
        image: busybox:1.36
        command: ["sh", "-c", "sleep 1d"]
EOF
kubectl rollout status -n project-analytics deploy/crunch --timeout=120s

# the proof pod: plain, so repelled by BOTH tainted nodes -> Pending
kubectl run bystander --image=nginx:1-alpine
sleep 5
kubectl get pod bystander -o wide
kubectl describe pod bystander | grep -A3 Events | tail -3

kubectl get pods -n project-analytics -o wide
echo "done; run: bash lab.sh verify"
