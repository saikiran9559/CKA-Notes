#!/usr/bin/env bash
# Scenario 01 solution.
# Exam source: kubernetes.io search "gateway" (Concepts > Gateway);
# both example blocks below are adapted from that page.
# Mental model: GatewayClass (given) <- Gateway (entry point)
#               <- HTTPRoute (attaches itself via parentRefs).
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main-gw
  namespace: gw-demo
spec:
  gatewayClassName: nginx-class     # binds to the GIVEN class
  listeners:
  - name: http                      # all three listener fields are
    protocol: HTTP                  # graded; name is required by
    port: 80                        # the API, not decoration
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-route
  namespace: gw-demo
spec:
  parentRefs:
  - name: main-gw                   # the ROUTE attaches to the gateway;
                                    # same namespace, so no namespace field
  hostnames:
  - "www.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix            # PathPrefix | Exact (case matters)
        value: /
    backendRefs:
    - name: web-svc                 # a Service, port REQUIRED
      port: 80
EOF

kubectl get gateway,httproute -n gw-demo
# status shows Programmed: False/Unknown because no controller runs
# here; the resources are still fully gradeable.
echo "done; run: bash lab.sh verify"
