#!/usr/bin/env bash
# Q7 solution.
# One probe per purpose:
#   startup   -> protects slow boots: liveness is DISABLED until it
#                passes (up to 30*2s here)
#   liveness  -> failure = container restart
#   readiness -> failure = removed from Service endpoints, NO restart
# The demo: Running 0/1 with zero endpoints, then touch the file and
# the pod joins the Service without any spec change.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: gatekeeper
  namespace: project-gate
  labels:
    run: gatekeeper
spec:
  containers:
  - name: gatekeeper
    image: nginx:1-alpine
    startupProbe:
      httpGet:
        path: /
        port: 80
      periodSeconds: 2
      failureThreshold: 30
    livenessProbe:
      httpGet:
        path: /
        port: 80
      periodSeconds: 10
    readinessProbe:
      exec:
        command: ["cat", "/tmp/healthy"]
      periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: gatekeeper-svc
  namespace: project-gate
spec:
  selector:
    run: gatekeeper
  ports:
  - port: 80
    targetPort: 80
EOF

# wait for Running-but-NotReady, then record the empty endpoints
sleep 12
kubectl get pod gatekeeper -n project-gate
EP=$(kubectl get endpoints gatekeeper-svc -n project-gate \
  -o jsonpath='{.subsets[*].addresses[*].ip}' | wc -w | tr -d ' ')
echo "$EP" > /opt/course/7/endpoints-before.txt
echo "endpoints before: $EP"

# flip readiness the honest way
kubectl -n project-gate exec gatekeeper -- touch /tmp/healthy
echo "waiting for the readiness probe to pass..."
kubectl -n project-gate wait --for=condition=Ready pod/gatekeeper --timeout=60s

kubectl get endpoints gatekeeper-svc -n project-gate
echo "done; run: bash lab.sh verify"
