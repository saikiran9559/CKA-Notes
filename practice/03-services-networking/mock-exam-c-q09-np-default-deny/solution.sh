#!/usr/bin/env bash
# Q9 solution.
# Pattern: policies are ADDITIVE allow-lists on top of a deny.
#   policy 1: select everything, allow nothing -> all ingress dead
#   policy 2: open exactly one corridor (namespace label + port)
# namespaceSelector selects NAMESPACES by THEIR labels; check them
# with: k get ns --show-labels. The DNS lookup of the service name
# still works (DNS egress from the clients is untouched; only
# ingress into project-api is filtered).
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: project-api
spec:
  podSelector: {}              # all pods in the namespace
  policyTypes:
  - Ingress                    # and no ingress rules = deny all
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-consumers
  namespace: project-api
spec:
  podSelector:
    matchLabels:
      app: api
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:       # ONE list item: namespaces with this label
        matchLabels:
          purpose: consumer
    ports:
    - protocol: TCP
      port: 80
EOF

echo "allowed (consumer):"
kubectl -n project-consumer exec consumer-client -- wget -qO- -T 2 api.project-api | head -1 || true
echo "blocked (default, times out):"
kubectl -n default exec outsider-client -- wget -qO- -T 2 api.project-api || true

echo "done; run: bash lab.sh verify"
