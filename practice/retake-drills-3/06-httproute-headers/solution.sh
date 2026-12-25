#!/usr/bin/env bash
# Drill 3-6 solution.
# Header-based routing vs weighted split (gateway-api/02 drilled the
# other one): weights randomize per request, header matching is
# deterministic per CALLER, which is what staged rollouts for test
# users need. Two things decide correctness here:
#   1. the header condition lives INSIDE matches[] next to path:
#      same item = AND (path AND header), like NetworkPolicy peers
#   2. rule precedence is by SPECIFICITY (more headers > fewer),
#      not YAML order, so the catch-all rule cannot shadow the beta
#      rule no matter where it is written
# Filters are per-rule: attach RequestHeaderModifier to the beta rule
# only; putting it route-wide would tag main traffic too (the
# verifier checks exactly that).
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop
  namespace: web
spec:
  parentRefs:
  - name: edge
  hostnames:
  - "shop.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
      headers:                 # path AND header, one matches item
      - name: x-beta
        value: "yes"
    filters:
    - type: RequestHeaderModifier
      requestHeaderModifier:
        add:
        - name: x-env
          value: beta
    backendRefs:
    - name: web-beta
      port: 9898
  - matches:                   # catch-all; loses precedence to the
    - path:                    # more specific rule above by spec
        type: PathPrefix
        value: /
    backendRefs:
    - name: web-main
      port: 9898
EOF

# wait until the controller accepts the route and nginx reloads;
# judging with a single curl right after apply races the reload
echo "waiting for the gateway to adopt the route..."
for _ in $(seq 1 15); do
  ACC=$(kubectl get httproute shop -n web \
    -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)
  BODY=$(curl -s --max-time 5 -H 'Host: shop.example.com' http://localhost:30080/ 2>/dev/null || true)
  [ "$ACC" = "True" ] && echo "$BODY" | grep -q hostname && break
  sleep 2
done

echo "--- plain ---"
curl -s --max-time 5 -H 'Host: shop.example.com' http://localhost:30080/ | grep hostname || true
echo "--- x-beta: yes ---"
curl -s --max-time 5 -H 'Host: shop.example.com' -H 'x-beta: yes' http://localhost:30080/ | grep hostname || true
echo "--- headers seen by beta ---"
curl -s --max-time 5 -H 'Host: shop.example.com' -H 'x-beta: yes' http://localhost:30080/headers | grep -i x-env || true
echo "done; run: bash lab.sh verify"
