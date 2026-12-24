#!/usr/bin/env bash
# Q9 solution.
# Exam path:
#   k -n project-snake get pods --show-labels     # confirm app labels
#   test open state: wget from backend-0 to each pod IP:port
#   docs search "network policies" -> copy example, trim to egress.
# Key design point: each list element under egress: is ONE rule where
# to: and ports: are ANDed. Writing TWO rules (db1+1111, db2+2222)
# prevents backend reaching db1 on 2222. One merged rule with both
# targets and both ports would allow that cross-connection and fails
# the tight-pairing check.
# Note: tests use pod IPs, so no DNS egress rule is needed. If your
# app resolved names you would also open UDP/TCP 53.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: np-backend
  namespace: project-snake
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
  - Egress
  egress:
  - to:                           # rule 1: db1 only on 1111
    - podSelector:
        matchLabels:
          app: db1
    ports:
    - protocol: TCP
      port: 1111
  - to:                           # rule 2: db2 only on 2222
    - podSelector:
        matchLabels:
          app: db2
    ports:
    - protocol: TCP
      port: 2222
EOF

DB1=$(kubectl get pod db1-0 -n project-snake -o jsonpath='{.status.podIP}')
VAULT=$(kubectl get pod vault-0 -n project-snake -o jsonpath='{.status.podIP}')
echo "allowed (should print db1):"
kubectl -n project-snake exec backend-0 -- wget -qO- -T 2 "$DB1:1111" || true
echo "blocked (should time out):"
kubectl -n project-snake exec backend-0 -- wget -qO- -T 2 "$VAULT:3333" || true

echo "done; run: bash lab.sh verify"
