#!/usr/bin/env bash
# Q12 solution.
# Lifecycle being graded:
#   Bound(Delete) -> patch policy -> Bound(Retain) -> delete PVC ->
#   Released (object kept, data kept, claimRef still recorded)
# The ORDER is everything: with Delete still active, deleting the
# PVC triggers the provisioner's deleter and the volume plus its
# directory are gone before any patch can land.
set -euo pipefail

PV=$(kubectl -n project-archive get pvc archive-pvc -o jsonpath='{.spec.volumeName}')
echo "bound PV: $PV"

# 1. protect FIRST
kubectl patch pv "$PV" \
  -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
kubectl get pv "$PV" -o jsonpath='policy now: {.spec.persistentVolumeReclaimPolicy}{"\n"}'

# 2. decommission
kubectl -n project-archive delete pod writer
kubectl -n project-archive delete pvc archive-pvc

# 3. PV survives as Released
sleep 5
kubectl get pv "$PV"

# 4. record the evidence location
HP=$(kubectl get pv "$PV" -o jsonpath='{.spec.hostPath.path}')
cat > /opt/course/12/retained.txt <<EOF
pv: ${PV}
path: ${HP}
EOF
cat /opt/course/12/retained.txt

echo "done; run: bash lab.sh verify"
