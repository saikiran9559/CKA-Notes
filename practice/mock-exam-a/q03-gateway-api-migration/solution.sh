#!/usr/bin/env bash
# Q3 solution.
# Exam path:
#   cat /opt/course/3/ingress.yaml          # read what must be replicated
#   k get gateway -n project-r500           # confirm the parent is 'main'
#   docs search: "HTTPRoute" -> copy the basic example, adjust.
# Trap: the two paths route to DIFFERENT services, so you need two
# rules (or two match+backend pairs); one rule with both matches and
# one backendRef would send /lobby traffic to web-desk.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: traffic-director
  namespace: project-r500
spec:
  parentRefs:
  - name: main                       # the existing Gateway
  hostnames:
  - "r500.worldique.com"             # from the old Ingress rule host
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /desk
    backendRefs:
    - name: web-desk
      port: 80
  - matches:
    - path:
        type: PathPrefix
        value: /lobby
    backendRefs:
    - name: web-lobby
      port: 80
EOF

# step 2: the Ingress is replaced, remove it
kubectl delete ingress world-wide-web -n project-r500

kubectl get httproute -n project-r500
echo "done; run: bash lab.sh verify"
