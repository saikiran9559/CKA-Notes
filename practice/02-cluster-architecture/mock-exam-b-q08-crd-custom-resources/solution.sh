#!/usr/bin/env bash
# Q8 solution.
# CRD = a new API type; the instance (custom resource) is ordinary
# YAML against that type. kubectl explain works because the CRD
# carries an openAPIV3Schema. Discovery tour worth memorizing:
#   k get crd | grep <group>
#   k api-resources | grep -i <kind>     (shows shortnames, scope)
#   k explain <plural>.spec
set -euo pipefail

# 1. install the CRD
kubectl apply -f /opt/course/8/crd.yaml
# wait until Established, else explain/create race ahead of the API
kubectl wait --for=condition=Established crd/backups.ops.rebels.org --timeout=60s

# 2. the explain output
kubectl explain backups.spec > /opt/course/8/spec-fields.txt
cat /opt/course/8/spec-fields.txt

# 3. a custom resource like any other object
kubectl apply -f - <<'EOF'
apiVersion: ops.rebels.org/v1
kind: Backup
metadata:
  name: nightly-db
  namespace: project-saturn
spec:
  target: postgres
  schedule: "0 2 * * *"
EOF

# 4. all CRDs of the group, one per line
kubectl get crd -o name | grep 'ops.rebels.org' | cut -d/ -f2 > /opt/course/8/crds.txt
cat /opt/course/8/crds.txt

kubectl -n project-saturn get backups
echo "done; run: bash lab.sh verify"
