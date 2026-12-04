#!/usr/bin/env bash
# Scenario 02 solution.
# The split lives INSIDE one rule: backendRefs is a LIST and each
# entry takes a weight. Two rules with one backend each would be
# path routing, not a canary. Weights are relative shares, not
# percentages (90/10 == 9/1); write what the task dictates.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop-route
  namespace: canary
spec:
  parentRefs:
  - name: shop-gw
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /shop
    backendRefs:
    - name: shop-v1
      port: 80
      weight: 90
    - name: shop-v2
      port: 80
      weight: 10
EOF

kubectl get httproute shop-route -n canary -o yaml | grep -A8 backendRefs
echo "done; run: bash lab.sh verify"
