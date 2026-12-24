#!/usr/bin/env bash
# Drill 3-3 solution.
# Diagnosis path:
#   kubectl get pods -n batch
#     -> a Running pod plus a trail of dead ones (STATUS varies:
#        Evicted / ContainerStatusUnknown / Error)
#   kubectl get pod <dead> -n batch -o jsonpath='{.status.reason}: {.status.message}'
#     -> "Evicted: Pod ephemeral local storage usage exceeds the
#         total limit of containers 20Mi."
# Three facts worth engraving:
#   1. the KUBELET evicts (periodic usage scan, ~10s), not the OOM
#      killer; exit codes and logs look innocent
#   2. emptyDir usage (without a medium) counts against the
#      CONTAINER's ephemeral-storage limit, plus logs + writable layer
#   3. Evicted pods are kept around as tombstones; the Deployment
#      keeps replacing them, which is exactly the "keeps vanishing"
#      symptom
set -euo pipefail

DEAD=$(kubectl get pods -n batch --field-selector=status.phase=Failed -o name | head -1)
[ -n "$DEAD" ] && kubectl get "$DEAD" -n batch -o jsonpath='{.status.reason}: {.status.message}{"\n"}'

echo "Evicted" > /root/r3-3-reason.txt

# fix: give the 60Mi write real headroom (200Mi), request matches
kubectl patch deploy logwriter -n batch --type=json -p '[
  {"op":"replace","path":"/spec/template/spec/containers/0/resources/limits/ephemeral-storage","value":"200Mi"},
  {"op":"replace","path":"/spec/template/spec/containers/0/resources/requests/ephemeral-storage","value":"100Mi"}]'
kubectl rollout status deploy/logwriter -n batch --timeout=120s

# sweep the tombstones
kubectl delete pods -n batch --field-selector=status.phase=Failed

kubectl get pods -n batch
echo "done; run: bash lab.sh verify"
