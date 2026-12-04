#!/usr/bin/env bash
# Q14 solution.
# Two objects, both creatable imperatively:
#   - secret TYPE matters: 'create secret tls' produces
#     kubernetes.io/tls with keys tls.crt/tls.key; a generic secret
#     with the same bytes is the classic wrong answer
#   - the Ingress tls block references the secret by name and must
#     list the SAME host as the rule, else the controller would
#     serve the default cert
set -euo pipefail

kubectl -n project-venus create secret tls shop-tls \
  --cert=/opt/course/14/shop.crt --key=/opt/course/14/shop.key

kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: shop
  namespace: project-venus
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - shop.venus.example.com
    secretName: shop-tls
  rules:
  - host: shop.venus.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: shop
            port:
              number: 80
EOF

kubectl -n project-venus get ingress,secret
echo "done; run: bash lab.sh verify"
