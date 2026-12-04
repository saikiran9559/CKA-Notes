#!/usr/bin/env bash
# Q6 solution.
# Diagnosis path:
#   k -n project-mars get pods            # db-0, db-1 Running: not a workload issue
#   nslookup db-0.db.project-mars.svc.cluster.local  # NXDOMAIN
#   k -n project-mars get sts db -o jsonpath='{.spec.serviceName}'  # "db"
#   k -n project-mars get svc             # ...and there IS no Service db
# Root cause: StatefulSets "require a Headless Service ... You are
# responsible for creating this Service" (docs, Limitations section).
# The API never validates it, so nothing ever errored.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: db                      # must equal sts .spec.serviceName
  namespace: project-mars
spec:
  clusterIP: None               # headless: per-pod A records
  selector:
    app: db
  ports:
  - port: 80
    targetPort: 80
EOF

kubectl -n project-mars scale sts db --replicas=3
kubectl rollout status -n project-mars sts/db --timeout=120s

kubectl run q6-test --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup db-2.db.project-mars.svc.cluster.local
echo "done; run: bash lab.sh verify"
