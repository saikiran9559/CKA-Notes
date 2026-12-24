#!/usr/bin/env bash
# Q5 solution.
# The layered model Gateway API grades you on:
#   Secret      -> certificate material (type kubernetes.io/tls)
#   Gateway     -> LISTENERS own ports + TLS (Terminate at :443)
#   HTTPRoute   -> routing, attached under a specific listener via
#                  parentRefs.sectionName
# Why sectionName matters here: the redirect route must bind to the
# http listener ONLY; bound to both it would redirect https traffic
# to https in a loop.
set -euo pipefail

kubectl -n project-west create secret tls web-tls \
  --cert=/opt/course/5/web.crt --key=/opt/course/5/web.key

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gateway
  namespace: project-west
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
  - name: https
    protocol: HTTPS
    port: 443
    hostname: "web.west.example.com"
    tls:
      mode: Terminate
      certificateRefs:
      - name: web-tls
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-route
  namespace: project-west
spec:
  parentRefs:
  - name: web-gateway
    sectionName: https          # only the TLS listener
  hostnames:
  - "web.west.example.com"
  rules:
  - backendRefs:
    - name: web
      port: 80
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-redirect
  namespace: project-west
spec:
  parentRefs:
  - name: web-gateway
    sectionName: http           # only the plain listener
  rules:
  - filters:
    - type: RequestRedirect
      requestRedirect:
        scheme: https
        statusCode: 301
EOF

kubectl -n project-west get gateway,httproute
echo "done; run: bash lab.sh verify"
