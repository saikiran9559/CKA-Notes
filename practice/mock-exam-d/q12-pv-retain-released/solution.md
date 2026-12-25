# Q12 walkthrough: retain a PV before deleting its claim

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Dynamically provisioned PVs inherit their reclaimPolicy from the
StorageClass, and for most provisioners that is `Delete`: the moment
the PVC is deleted, the provisioner's deleter destroys the PV object
AND the data on disk. The lifecycle being graded here is
Bound(Delete) -> patch policy -> Bound(Retain) -> delete PVC ->
Released. `Released` means the PV object survives, the data
survives, and the old claimRef stays recorded, which also makes the
volume non-reusable until an admin clears that claimRef: exactly
what auditors want. The ORDER is everything: patch before deleting
the PVC, because with `Delete` still active there is nothing left to
patch a moment after the claim goes.

## Step 1: find the PV behind the claim

```bash
PV=$(kubectl -n project-archive get pvc archive-pvc -o jsonpath='{.spec.volumeName}')
echo "bound PV: $PV"
```

Expected: a provisioner-generated name like `pvc-3f2a...`. The PVC's
`.spec.volumeName` is the binding; everything else in this task acts
on that PV.

## Step 2: protect FIRST: patch the reclaimPolicy

```bash
kubectl patch pv "$PV" \
  -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
kubectl get pv "$PV" -o jsonpath='policy now: {.spec.persistentVolumeReclaimPolicy}{"\n"}'
```

Expected: `persistentvolume/... patched`, then `policy now: Retain`.
Always read the policy back before touching the claim; this is the
one step where getting the order wrong is unrecoverable.

## Step 3: decommission pod and claim

```bash
kubectl -n project-archive delete pod writer
kubectl -n project-archive delete pvc archive-pvc
```

The pod goes first; a PVC in active use by a pod is protected by the
`kubernetes.io/pvc-protection` finalizer and its deletion would just
hang until the pod is gone.

## Step 4: confirm the PV survived as Released

```bash
sleep 5
kubectl get pv "$PV"
```

Expected: STATUS `Released`, RECLAIM POLICY `Retain`, and the CLAIM
column still showing `project-archive/archive-pvc`. Released, not
Available: the claimRef is kept on purpose, and the provisioner did
NOT delete anything because the policy was Retain when the claim
disappeared.

## Step 5: record where the data physically lives

local-path provisions hostPath volumes, so the PV spec names the
directory on the node:

```bash
HP=$(kubectl get pv "$PV" -o jsonpath='{.spec.hostPath.path}')
cat > /opt/course/12/retained.txt <<EOF
pv: ${PV}
path: ${HP}
EOF
cat /opt/course/12/retained.txt
```

Expected: two lines, `pv: pvc-...` and `path:
/opt/local-path-provisioner/...`, matching the dictated format
exactly.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: PV exists with Retain and Released, the data file
is still on the node's disk, and `retained.txt` holds both facts.

## What to remember for the exam

- Dynamic provisioning usually means reclaimPolicy `Delete`; "keep
  the data" tasks are always patch-to-Retain-FIRST, then delete the
  claim. Wrong order destroys the volume.
- The patch one-liner:
  `kubectl patch pv <name> -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'`.
- PVC -> PV lookup is `.spec.volumeName` on the claim; PV -> disk
  location is `.spec.hostPath.path` (for hostPath/local-path).
- Released vs Available: Released keeps the old claimRef and cannot
  be re-bound until an admin clears it; it is the safe archival
  state, not an error.
- Delete the consuming pod before the PVC; pvc-protection makes the
  claim deletion hang otherwise.
