# Q3 walkthrough: drain blocked by overlapping PDBs

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

`kubectl drain` does not delete pods, it asks the eviction API, and
the eviction API consults PodDisruptionBudgets. Two distinct
failures look similar but are not. An EXHAUSTED budget returns
HTTP 429 "cannot evict as it would violate the pod's disruption
budget": drain retries and eventually wins as replacements come up.
A pod matched by MORE THAN ONE PDB is rejected outright: the API
cannot decide which budget to charge, so eviction errors forever and
drain never finishes. The fix for the second case is structural:
make exactly one PDB match each pod, then drain proceeds normally,
evicting one pod at a time while the budget keeps 2 available.

## Step 1: reproduce and READ the drain error

```bash
kubectl drain node01 --ignore-daemonsets
```

Expected: repeated lines like
`error when evicting pods/"checkout-..." ... This pod has more than
one PodDisruptionBudget`. This exact wording is the whole diagnosis:
not a violated budget, but multiple budgets matching the same pod.
Ctrl-C the drain and go look at the PDBs.

## Step 2: list the PDBs and compare selectors with pod labels

```bash
kubectl -n project-pluto get pdb
kubectl -n project-pluto get pods --show-labels
```

Expected: two PDBs, `checkout-guard` selecting `app=checkout` and
`frontend-guard` selecting `tier=frontend`, while the checkout pods
carry BOTH labels. Both selectors match every checkout pod, which is
exactly the "more than one PodDisruptionBudget" condition. Root
cause found.

## Step 3: remove the overlapping PDBs

```bash
kubectl delete pdb checkout-guard frontend-guard -n project-pluto --ignore-not-found
```

The task demands exactly ONE PDB named `checkout-pdb` remains, so
both existing ones go. Deleting only one would leave the wrong name
and the wrong spec; the Deployment itself must not be touched.

## Step 4: create the single correct PDB

```bash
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
```

Dictated fields: the name `checkout-pdb` and `minAvailable: 2` come
straight from the task. The selector `app: checkout` matches the
checkout pods with a single PDB, which is what unblocks eviction.
`kubectl -n project-pluto get pdb` now shows ALLOWED DISRUPTIONS 1
(3 replicas minus 2 that must stay).

## Step 5: drain node01 and leave it cordoned

```bash
kubectl drain node01 --ignore-daemonsets --delete-emptydir-data --timeout=180s
```

Expected: evictions succeed one at a time; replacement pods schedule
onto the controlplane (the Deployment tolerates its taint), and at
every moment 2 pods stay available, satisfying the budget. The task
says maintenance is ongoing, so NO uncordon: resist the reflex.

## Step 6: prove it

```bash
kubectl get pods -n project-pluto -o wide   # 3 checkout pods Running, all on controlplane
kubectl get node node01                     # Ready,SchedulingDisabled
bash lab.sh verify
```

## What to remember for the exam

- Read drain errors word for word. "more than one PodDisruptionBudget"
  = overlapping selectors, fix the PDBs. "would violate the pod's
  disruption budget" (429) = budget exhausted, check replica health
  and capacity instead.
- Debug PDB issues by putting `get pdb` output next to
  `get pods --show-labels`; every pod should be matched by at most
  one PDB.
- PDBs gate EVICTIONS (drain, node pressure), not plain
  `kubectl delete pod` and not rolling updates.
- Do only what the task asks: here drain and LEAVE cordoned;
  an automatic uncordon would fail the check.
- Drains unblock because replacement pods can land somewhere; always
  confirm where the evicted replicas rescheduled.
