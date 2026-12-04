#!/usr/bin/env bash
# Scenario 05 solution.
# Diagnosis: k get pv keep-pv            -> STATUS Released
#            k get pv keep-pv -o yaml    -> spec.claimRef still names the
#            DELETED old-claim (with its uid). A Released PV is reserved
#            for that dead claim; nobody else may bind it. Retain works
#            as designed: data preserved, rebinding is a human decision.
set -euo pipefail

# the entire fix: drop the stale reservation
kubectl patch pv keep-pv --type=json -p '[{"op":"remove","path":"/spec/claimRef"}]'

# PV flips Released -> Available, the controller binds the waiting claim
echo "waiting for the bind..."
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/new-claim -n rebind --timeout=60s

kubectl get pv keep-pv
kubectl get pvc -n rebind
echo "done; run: bash lab.sh verify"
