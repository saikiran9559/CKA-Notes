#!/usr/bin/env bash
# Q16 solution.
# The plain-Service canary pattern:
#   - Service selects a SHARED label (app=web) and ignores track
#   - both deployments carry the shared label plus their own track
#   - traffic share == endpoint share: 1 canary / 4 total = ~25%
# Contrast with the other patterns in this series: Gateway weights
# (exact percentages) and blue-green (instant switch). Replica-ratio
# is the zero-infrastructure variant; its ratios are coarse.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-canary
  namespace: project-canary
spec:
  replicas: 1
  selector:
    matchLabels: {app: web, track: canary}
  template:
    metadata:
      labels:
        app: web             # joins the Service's selection
        track: canary        # distinguishes it from stable
    spec:
      containers:
      - name: web
        image: httpd:2-alpine
EOF

kubectl rollout status -n project-canary deploy/web-canary --timeout=120s
kubectl get endpoints web -n project-canary

kubectl run q16-smoke --rm -i --image=busybox:1.36 --restart=Never --quiet \
  -- sh -c 'for i in $(seq 20); do wget -qO- -T2 web.project-canary 2>/dev/null | head -1; done' \
  | sort | uniq -c
echo "done; run: bash lab.sh verify"
