#!/usr/bin/env bash
# Scenario 02 solution.
# Diagnosis path you would walk in the exam:
#   kubectl describe pvc logs-claim -n fixit        # events: no PV matches
#   kubectl get pv pv-logs -o yaml                  # class manual, 2Gi, RWO
#   kubectl get pvc logs-claim -n fixit -o yaml     # class standard, 5Gi  <- two mismatches
# PVC spec is immutable, so: delete and recreate with both fields fixed.
# The PV and the pod are left untouched, per the constraints.
set -euo pipefail

kubectl delete pvc logs-claim -n fixit --wait=false || true
# the Pending pod holds no pvc-protection finalizer problem here since
# the claim never bound; if delete hangs, the pod must go first.

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: logs-claim
  namespace: fixit
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual            # FIX 1: match the PV (was: standard)
  resources:
    requests:
      storage: 2Gi                    # FIX 2: <= PV capacity (was: 5Gi)
EOF

echo "waiting for bind and pod start (the stuck pod recovers by itself)..."
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/logs-claim -n fixit --timeout=60s
kubectl wait --for=condition=Ready pod/log-writer -n fixit --timeout=120s

kubectl get pvc,pod -n fixit
echo "done; run: bash lab.sh verify"
