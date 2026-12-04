#!/usr/bin/env bash
# Q16 solution.
# Diagnosis path:
#   k -n project-portal exec portal-client -- wget -qO- -T2 portal-svc  # times out
#   k -n project-portal get endpoints portal-svc    # <none>: selector problem
#   k -n project-portal get pods --show-labels      # app=portal-api
#   k -n project-portal get svc portal-svc -o yaml  # selector app=portal-apii (typo)
#                                                   # AND targetPort 8080 (nginx is on 80)
# Empty endpoints = selector mismatch. Fixing only the selector would
# populate endpoints but wget would get connection refused via the
# wrong targetPort; both must be fixed.
set -euo pipefail

kubectl -n project-portal patch svc portal-svc --type merge -p '
spec:
  selector:
    app: portal-api
  ports:
  - port: 80
    targetPort: 80
'

kubectl -n project-portal get endpoints portal-svc
kubectl -n project-portal exec portal-client -- wget -qO- -T 2 portal-svc | head -4

# ExternalName: pure DNS CNAME, no endpoints involved
kubectl -n project-portal create service externalname legacy-db \
  --external-name db.legacy.example.com

kubectl -n project-portal get svc
echo "done; run: bash lab.sh verify"
