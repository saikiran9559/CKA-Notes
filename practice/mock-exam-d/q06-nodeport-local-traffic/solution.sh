#!/usr/bin/env bash
# Q6 solution.
# externalTrafficPolicy in one line each:
#   Cluster (default): any node forwards to any endpoint, extra hop,
#                      SNAT (client IP lost), every node answers
#   Local:             only nodes WITH a local endpoint answer; no
#                      SNAT, client IP preserved, uneven balancing
# The pod is pinned to node01, so with Local the controlplane's
# :30080 drops traffic. That asymmetry is the graded observation.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: echo-np
  namespace: project-edge
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: echo
  ports:
  - port: 80
    targetPort: 80
    nodePort: 30080
EOF

sleep 5    # one kube-proxy sync round

echo "controlplane (expected: no answer):"
curl -s -m 3 localhost:30080 | head -1 || echo "(no answer, as expected)"
echo "node01 (expected: nginx page):"
ssh -o StrictHostKeyChecking=no node01 'curl -s -m 3 localhost:30080' | head -1

echo "node01" > /opt/course/6/serving-node.txt
echo "done; run: bash lab.sh verify"
