#!/usr/bin/env bash
# Q6 solution.
# Blue-green vs rolling update: with blue-green BOTH versions run at
# full strength and the Service selector is the switch. Cutover and
# rollback are instant label edits, no pod churn. Cost: double the
# replicas while both colors run.
# The discipline graded here: green reaches 2/2 BEFORE the selector
# moves, and blue stays untouched afterwards.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-green
  namespace: project-colors
spec:
  replicas: 2
  selector:
    matchLabels: {app: web, version: green}
  template:
    metadata:
      labels: {app: web, version: green}
    spec:
      containers:
      - name: web
        image: httpd:2-alpine
EOF

# gate: green fully ready before any traffic moves
kubectl rollout status -n project-colors deploy/web-green --timeout=120s

# the cutover: one selector patch
kubectl -n project-colors patch svc web \
  -p '{"spec":{"selector":{"app":"web","version":"green"}}}'

kubectl get endpoints web -n project-colors
kubectl run q6-check --rm -i --image=busybox:1.36 --restart=Never --quiet \
  -- wget -qO- -T 3 web.project-colors | head -2

echo "rollback would be: patch the selector back to version: blue"
echo "done; run: bash lab.sh verify"
