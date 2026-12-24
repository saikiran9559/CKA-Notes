#!/usr/bin/env bash
# Q5 solution.
# Gateway API traffic-splitting facts that matter here:
#   - weight defaults to 1 if unspecified; a single backend gets 100%
#   - weights are PROPORTIONAL: traffic = weight / sum(weights),
#     so 80/20 == 8/2 == 4/1
#   - both backendRefs must sit in ONE rule; two rules would need
#     distinct matches and would not split anything
#   - weight: 0 keeps the backend configured but sends no traffic;
#     the docs present it as the instant-rollback pattern
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-canary
  namespace: project-neptune
spec:
  parentRefs:
  - name: main
  hostnames:
  - "web.neptune.example.com"
  rules:
  - backendRefs:
    - name: web-v1
      port: 80
      weight: 80
    - name: web-v2
      port: 80
      weight: 20
EOF

# rollback manifest: same route, v2 muted. Written, NOT applied.
cat > /opt/course/5/rollback.yaml <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-canary
  namespace: project-neptune
spec:
  parentRefs:
  - name: main
  hostnames:
  - "web.neptune.example.com"
  rules:
  - backendRefs:
    - name: web-v1
      port: 80
      weight: 100
    - name: web-v2
      port: 80
      weight: 0
EOF

kubectl get httproute web-canary -n project-neptune -o yaml | grep -A8 backendRefs
echo "done; run: bash lab.sh verify"
