#!/usr/bin/env bash
# Scenario 04 solution.
# Lesson: value precedence and the two faces of `helm get values`.
#   precedence (low -> high): chart defaults < -f file < --set
# So one command can take the ticket's file AND the last-minute
# override; --set replicaCount=2 beats the file's 3 while the file's
# ui.message still applies. Afterwards:
#   helm get values          = only what YOU supplied (file + set merged)
#   helm get values --all    = chart defaults merged in = what actually runs
set -euo pipefail

# 1. the ticket's values file; ui.message is NESTED, indentation matters
cat > /root/web-values.yaml <<'EOF'
replicaCount: 3
ui:
  message: "cka practice"
EOF

# 2. one install, both sources; --set wins the replicaCount conflict
helm install shop podinfo/podinfo --version 6.5.4 \
  -n valuesns --create-namespace \
  -f /root/web-values.yaml \
  --set replicaCount=2

# 3. record the two views of the release's values
helm get values shop -n valuesns -o yaml > /root/user-values.yaml
helm get values shop -n valuesns -o yaml --all > /root/all-values.yaml

# sanity: 2 replicas (not the file's 3), message env present
kubectl rollout status deploy shop-podinfo -n valuesns --timeout=120s
kubectl get deploy shop-podinfo -n valuesns -o jsonpath='{.spec.replicas}{"\n"}'
echo "done; run: bash lab.sh verify"
