#!/usr/bin/env bash
# Q8 solution.
# Exam path: generate the deployment, then add podAntiAffinity that
# matches the Pod's OWN label with topologyKey kubernetes.io/hostname:
# "do not schedule me where a pod with id=very-important already runs".
# With 2 schedulable nodes + 3 replicas, pod 3 stays Pending; its
# describe shows: 1 node untolerated taint, 2 nodes didn't match
# anti-affinity. That event text is how you confirm it worked.
# Alternative accepted: topologySpreadConstraints maxSkew=1,
# whenUnsatisfiable=DoNotSchedule.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: deploy-important
  namespace: project-tiger
  labels:
    id: very-important
spec:
  replicas: 3
  selector:
    matchLabels:
      id: very-important
  template:
    metadata:
      labels:
        id: very-important
    spec:
      containers:
      - name: container1
        image: nginx:1-alpine
      - name: container2
        image: registry.k8s.io/pause:3.10
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchLabels:
                id: very-important      # must match the pod's own label
            topologyKey: kubernetes.io/hostname
EOF

sleep 8
kubectl get pods -n project-tiger -l id=very-important -o wide
echo ""
echo "expect: 2 Running on different nodes, 1 Pending."
echo "done; run: bash lab.sh verify"
