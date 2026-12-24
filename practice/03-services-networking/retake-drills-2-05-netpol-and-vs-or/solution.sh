#!/usr/bin/env bash
# Drill 2-5 solution.
# The entire lesson is one dash. Inside ingress[].from:
#
#   AND (what this task needs):          OR (the trap):
#   - namespaceSelector: ...             - namespaceSelector: ...
#     podSelector: ...                   - podSelector: ...
#   (ONE item, both conditions)          (TWO items, either passes)
#
# With OR, intruder/web gets in because its POD label matches item 2
# even though its namespace matches nothing. Functional tests catch
# this instantly; eyeballing the YAML often does not.
# Also note: the first policy selecting a pod flips it to default
# deny for the listed directions, so no separate deny-all is needed.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: db-allow
  namespace: backend
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:          # ONE list item:
        matchLabels:
          tier: frontend
      podSelector:                # no dash here = same peer = AND
        matchLabels:
          role: client
    ports:
    - protocol: TCP
      port: 80
EOF

DB_IP=$(kubectl get pod db -n backend -o jsonpath='{.status.podIP}')
echo "allowed client:"
kubectl exec -n frontend web -- wget -qO- -T 3 "http://$DB_IP" | head -2
echo "blocked clients (both should time out):"
kubectl exec -n frontend other -- wget -qO- -T 3 "http://$DB_IP" 2>&1 | tail -1 || true
kubectl exec -n intruder web  -- wget -qO- -T 3 "http://$DB_IP" 2>&1 | tail -1 || true

echo "done; run: bash lab.sh verify"
