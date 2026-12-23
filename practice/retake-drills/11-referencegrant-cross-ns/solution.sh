#!/usr/bin/env bash
# Drill 11 solution.
# Cross-namespace references in Gateway API are DENY by default; the
# TARGET namespace must consent with a ReferenceGrant. Two objects:
#   HTTPRoute (shop):    backendRef gains `namespace: payments`
#   ReferenceGrant (payments): from HTTPRoute/shop -> to Service
# Grant lives where the TARGET lives; that direction is the part
# people invert under exam pressure.
set -euo pipefail

CURL=(curl -s -o /dev/null -w '%{http_code}\n' --max-time 5
      -H 'Host: shop.example.com' http://localhost:30080/pay)

# Step 1: the route alone. The backendRef crosses into payments, so
# the controller marks ResolvedRefs=False (RefNotPermitted) and the
# gateway serves 500 for /pay.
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
EOF

sleep 5
echo "--- without the grant (expect 500 / RefNotPermitted) ---"
"${CURL[@]}" || true
kubectl get httproute checkout -n shop \
  -o jsonpath='{range .status.parents[0].conditions[?(@.type=="ResolvedRefs")]}{.status} {.reason}{"\n"}{end}'

# Step 2: the grant, in the TARGET namespace.
kubectl apply -f - <<'EOF'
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

sleep 5
echo "--- with the grant (expect 200 / ResolvedRefs True) ---"
"${CURL[@]}"
kubectl get httproute checkout -n shop \
  -o jsonpath='{range .status.parents[0].conditions[?(@.type=="ResolvedRefs")]}{.status} {.reason}{"\n"}{end}'

kubectl get httproute -n shop
kubectl get referencegrant -n payments
echo "done; run: bash lab.sh verify"
