#!/usr/bin/env bash
# Q10 solution.
# Why behavior matters: default HPA scale-down waits 300s and can
# then remove many pods at once; the dictated rules say "wait 120s
# of stable low load, then shed at most 1 pod per minute" and "grow
# by at most 2 pods per minute". That asymmetry (cautious down,
# brisk up) is the standard anti-flapping profile.
# Remember: utilization % is relative to REQUESTS; without cpu
# requests the HPA shows <unknown> forever.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: api
  namespace: project-scale
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: api
  minReplicas: 2
  maxReplicas: 6
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 60
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 120
      policies:
      - type: Pods
        value: 1
        periodSeconds: 60
    scaleUp:
      policies:
      - type: Pods
        value: 2
        periodSeconds: 60
EOF

echo "waiting for the first metric sample (up to ~90s)..."
for i in $(seq 1 30); do
  CUR=$(kubectl get hpa api -n project-scale \
    -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' 2>/dev/null)
  [ -n "$CUR" ] && break
  sleep 5
done

kubectl get hpa -n project-scale | tee /opt/course/10/hpa.txt
echo "done; run: bash lab.sh verify"
