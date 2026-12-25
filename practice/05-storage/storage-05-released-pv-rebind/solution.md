# Scenario 05 walkthrough: rebind a Released PV

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

When a bound claim is deleted and the PV's reclaim policy is
`Retain`, the PV does NOT become Available; it becomes RELEASED,
and its `spec.claimRef` still names the dead claim, name and uid.
A Released PV is reserved for that exact dead claim, so no new
claim can bind it, no matter how perfectly the specs match. This is
Retain working as designed: the data survives, and rebinding is a
deliberate human decision. The decision is executed by removing the
stale claimRef, which flips the PV to Available and lets the
controller bind the waiting claim.

## Step 1: confirm the symptom precisely

```bash
kubectl get pvc -n rebind
kubectl get pv keep-pv
```

Expected: `new-claim` Pending, and `keep-pv` with STATUS
`Released`. That status is the whole diagnosis in one word: the PV
is not free, it is mourning a deleted claim. A Pending claim next
to a Released PV is this exact textbook situation.

## Step 2: look at the stale reservation

```bash
kubectl get pv keep-pv -o yaml
```

Expected, under spec:

```yaml
claimRef:
  name: old-claim
  namespace: rebind
  uid: 3f1c...          <- the DELETED claim's uid
```

Root cause found: the claimRef still points at the deleted claim,
including its uid. Even recreating a claim with the same name would
not help; the uid can never match again. The reservation itself
must go.

## Step 3: remove the stale claimRef, nothing else

```bash
kubectl patch pv keep-pv --type=json -p '[{"op":"remove","path":"/spec/claimRef"}]'
```

A JSON-patch `remove` surgically deletes the claimRef block and
touches no other field, which satisfies the constraints: the PV
object survives (same uid, which the verifier checks), reclaim
policy stays Retain, capacity stays 1Gi. Deleting and recreating
the PV would "work" in a toy lab but fails this grader and, in real
life, risks the data the Retain policy exists to protect.
Alternative with the same effect: `kubectl edit pv keep-pv` and
delete the whole claimRef block.

## Step 4: watch the controller bind the waiting claim

```bash
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/new-claim -n rebind --timeout=60s
```

Expected: the wait returns within seconds. The PV flips Released ->
Available, the binding controller notices the Pending `new-claim`
with a matching spec, and binds it. No touching of the claim is
needed; it was correct all along.

## Step 5: prove it

```bash
kubectl get pv keep-pv
kubectl get pvc -n rebind
bash lab.sh verify
```

Expected: `keep-pv Bound ... rebind/new-claim`, `new-claim Bound
keep-pv`, verify all green including the untouched-PV check.

## What to remember for the exam

- Retain + deleted claim = PV status `Released`, not Available; the
  stale `spec.claimRef` (with the dead claim's uid) is what blocks
  rebinding.
- The fix is one command:
  `kubectl patch pv <pv> --type=json -p '[{"op":"remove","path":"/spec/claimRef"}]'`.
- Never delete-and-recreate a Retain PV to "free" it; the object
  (and in production the data behind it) must survive. Graders can
  compare uids.
- A perfectly matching Pending claim next to a Released PV is the
  signature; check `kubectl get pv` STATUS before diffing specs.
- Released -> Available -> Bound happens automatically once the
  claimRef is gone; the waiting claim needs no changes.
