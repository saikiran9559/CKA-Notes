#!/usr/bin/env bash
# Drill 11 solution.
# Cross-namespace references in Gateway API are DENY by default; the
# TARGET namespace must consent with a ReferenceGrant. Two objects:
#   HTTPRoute (shop):    backendRef gains `namespace: payments`
#   ReferenceGrant (payments): from HTTPRoute/shop -> to Service
# Grant lives where the TARGET lives; that direction is the part
# people invert under exam pressure.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: checkout
  namespace: shop
spec:
  parentRefs:
  - name: main
  hostnames:
  - "shop.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /pay
    backendRefs:
    - name: payments-api
      namespace: payments        # cross-namespace: needs the grant below
      port: 80
---
apiVersion: gateway.networking.k8s.io/v1beta1
kind: ReferenceGrant
metadata:
  name: allow-shop-routes
  namespace: payments            # lives in the TARGET namespace
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: shop
  to:
  - group: ""
    kind: Service
EOF

kubectl get httproute -n shop
kubectl get referencegrant -n payments
echo "done; run: bash lab.sh verify"
