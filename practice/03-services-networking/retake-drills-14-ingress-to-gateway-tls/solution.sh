#!/usr/bin/env bash
# Drill 14 solution.
# The conversion map (memorize this, it IS the exam question):
#   Ingress.spec.tls[].secretName  -> Gateway.listeners[].tls.certificateRefs[].name
#   Ingress.spec.tls[].hosts       -> Gateway.listeners[].hostname
#   Ingress ingressClassName       -> Gateway.gatewayClassName
#   Ingress.rules[].host           -> HTTPRoute.hostnames[]
#   Ingress paths[]                -> HTTPRoute.rules[].matches + backendRefs
# The pitfall that cost points on the real exam: there is NO cert
# field on an HTTPRoute. TLS is LISTENER configuration; the route
# only attaches beneath it.
set -euo pipefail

# read what must be replicated
grep -E 'host|path:|secretName|name: store-' /opt/course/r14/old-ingress.yaml

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: store-gateway
  namespace: project-store
spec:
  gatewayClassName: nginx
  listeners:
  - name: https
    protocol: HTTPS
    port: 443
    hostname: "store.example.com"
    tls:
      mode: Terminate
      certificateRefs:
      - name: store-tls          # the EXISTING secret, reused as-is
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: store
  namespace: project-store
spec:
  parentRefs:
  - name: store-gateway
  hostnames:
  - "store.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: store-web
      port: 80
  - matches:
    - path:
        type: PathPrefix
        value: /cart
    backendRefs:
    - name: store-cart
      port: 80
EOF

kubectl delete ingress store -n project-store

kubectl -n project-store get gateway,httproute
echo "done; run: bash lab.sh verify"
