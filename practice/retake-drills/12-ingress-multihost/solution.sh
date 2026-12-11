#!/usr/bin/env bash
# Drill 12 solution.
# Ingress anatomy on display:
#   rules[]      -> one entry PER HOST, each with its own path list
#   pathType     -> Exact (literal) vs Prefix (segment-wise subtree)
#   defaultBackend -> catches everything NO rule matches, incl.
#                     unknown hosts; it sits BESIDE rules, not inside
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: sites
  namespace: project-sites
spec:
  ingressClassName: nginx
  defaultBackend:
    service:
      name: site-fallback
      port:
        number: 80
  rules:
  - host: www.sites.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: site-www
            port:
              number: 80
  - host: api.sites.example.com
    http:
      paths:
      - path: /v2/status
        pathType: Exact            # literal match only
        backend:
          service:
            name: site-api
            port:
              number: 80
      - path: /v2
        pathType: Prefix           # /v2 and everything below
        backend:
          service:
            name: site-api
            port:
              number: 80
EOF

kubectl -n project-sites describe ingress sites
echo "done; run: bash lab.sh verify"
