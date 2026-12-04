#!/usr/bin/env bash
# Q3 solution.
# Diagnosis path:
#   kubectl drain node01 --ignore-daemonsets
#     -> "error when evicting ... This pod has more than one
#        PodDisruptionBudget" (the eviction API REJECTS pods matched
#        by multiple PDBs; different failure than an exhausted budget,
#        which would be a 429 "cannot evict as it would violate...")
#   kubectl -n project-pluto get pdb
#     -> checkout-guard (app=checkout) AND frontend-guard (tier=frontend)
#   kubectl -n project-pluto get pods --show-labels
#     -> checkout pods carry BOTH labels -> both PDBs match -> rejection
# Fix: one PDB only, per the task named checkout-pdb with minAvailable 2.
set -euo pipefail

kubectl delete pdb checkout-guard frontend-guard -n project-pluto --ignore-not-found

kubectl apply -f - <<'EOF'
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: checkout-pdb
  namespace: project-pluto
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: checkout
EOF

# now the drain works: evictions happen one at a time, replacements
# land on the controlplane (the deployment tolerates its taint), and
# 2 pods stay available throughout, satisfying the budget.
kubectl drain node01 --ignore-daemonsets --delete-emptydir-data --timeout=180s

# task says LEAVE it cordoned; no uncordon here.
kubectl get pods -n project-pluto -o wide
kubectl get node node01
echo "done; run: bash lab.sh verify"
