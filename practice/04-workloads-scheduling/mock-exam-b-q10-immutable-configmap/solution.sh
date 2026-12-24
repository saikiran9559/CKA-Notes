#!/usr/bin/env bash
# Q10 solution.
# Diagnosis path:
#   k -n project-config edit cm app-config
#     -> "data: Forbidden: field is immutable when `immutable` is set"
#   k -n project-config get cm app-config -o yaml | grep immutable
#     -> immutable: true
# Immutable ConfigMaps cannot be updated, period. The intended ops
# pattern is versioned ConfigMaps + a rollout, which is exactly what
# the task walks through. Bonus fact: env vars are snapshot at
# container start, so even a mutable edit would need a rollout.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config-v2
  namespace: project-config
immutable: true
data:
  DB_HOST: db.prod.internal      # the fix
  APP_MODE: production           # carried over unchanged
EOF

# switch the deployment to the new name; template change -> rollout
kubectl -n project-config patch deploy web --type json -p '[
  {"op": "replace",
   "path": "/spec/template/spec/containers/0/envFrom/0/configMapRef/name",
   "value": "app-config-v2"}
]'
kubectl rollout status -n project-config deploy/web --timeout=120s

kubectl -n project-config delete cm app-config

kubectl -n project-config exec deploy/web -- sh -c 'env | grep -E "DB_HOST|APP_MODE"'
echo "done; run: bash lab.sh verify"
