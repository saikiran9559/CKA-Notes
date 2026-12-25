# Scenario 02 walkthrough: fix the Pending PVC

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A PVC binds a static PV only when ALL binding rules hold: the
storageClassName strings are equal, the request fits the PV's
capacity, and the access modes are compatible. A claim that misses
ANY rule sits in Pending forever, and a pod using that claim sits
in Pending with it. The repair twist this scenario drills: PVC spec
is IMMUTABLE (except size increases on expandable classes), so you
never edit a broken claim, you delete and recreate it with the
fields fixed. The pod can stay; it starts by itself the moment its
claim binds.

## Step 1: confirm the symptom precisely

```bash
kubectl get pvc,pod -n fixit
kubectl describe pvc logs-claim -n fixit
```

Expected: both `logs-claim` and `log-writer` Pending, and the PVC
events say no PV matches (wording like "no persistent volumes
available for this claim"). That event means a matching failure,
so the next move is a side-by-side comparison of claim and volume.

## Step 2: compare the PVC and PV side by side

```bash
kubectl get pv pv-logs -o yaml
kubectl get pvc logs-claim -n fixit -o yaml
```

Expected findings:

```
PV  pv-logs:     storageClassName: manual,   capacity 2Gi, RWO
PVC logs-claim:  storageClassName: standard, request 5Gi
```

TWO mismatches, and both must be fixed: the class strings differ
(`standard` vs `manual`), and the request (5Gi) exceeds the
capacity (2Gi). Walk every binding rule; fixing only the class
would leave the size rule still failing and the claim still
Pending.

## Step 3: delete the claim (spec is immutable)

```bash
kubectl delete pvc logs-claim -n fixit --wait=false
```

`kubectl edit` on those fields is rejected, so delete-and-recreate
is the only path. The delete completes cleanly here because the
claim never bound and the pod never mounted it; if a delete ever
hangs on the pvc-protection finalizer, the consuming pod must go
first.

## Step 4: recreate it with both fields fixed

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: logs-claim
  namespace: fixit
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  resources:
    requests:
      storage: 2Gi
EOF
```

Fix 1: `storageClassName: manual` matches the PV. Fix 2: request
2Gi fits the 2Gi capacity. The PV is untouched and no StorageClass
is created, exactly as the constraints demand; the claim is the
only object that changes.

## Step 5: watch the bind and the pod recover

```bash
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/logs-claim -n fixit --timeout=60s
kubectl wait --for=condition=Ready pod/log-writer -n fixit --timeout=120s
```

Expected: claim Bound to pv-logs, then the pod goes Running ON ITS
OWN. The scheduler retries Pending pods; once the claim binds,
`log-writer` schedules and starts without you touching it, which is
why the constraint said to leave the pod alone.

## Step 6: prove it

```bash
kubectl get pvc,pod -n fixit
bash lab.sh verify
```

Expected: `logs-claim Bound pv-logs`, `log-writer Running`, verify
all green, PV still 2Gi class manual.

## What to remember for the exam

- Pending PVC diagnosis: describe the claim for events, then diff
  claim vs PV on class, size, and access modes. Check ALL rules;
  there can be more than one mismatch.
- PVC spec is immutable; the fix is always delete and recreate,
  never edit.
- A pod Pending on a Pending claim heals itself after the bind; do
  not delete or recreate a correct pod.
- Request must be <= PV capacity; a claim can never bind a volume
  smaller than it asks for.
- Constraints like "do not touch the PV" are graded; fix the
  smallest object that solves the problem.
