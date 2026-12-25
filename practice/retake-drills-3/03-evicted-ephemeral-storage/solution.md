# Drill 3-3 walkthrough: pods keep vanishing, node looks fine

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

When a container's writes to an emptyDir (without a memory medium),
its logs, and its writable layer together exceed the container's
`ephemeral-storage` LIMIT, the KUBELET evicts the pod. Three facts
worth engraving:

1. The kubelet evicts via a periodic usage scan (~10s), not the OOM
   killer; exit codes and app logs look completely innocent.
2. Evicted pods are kept around as tombstones (phase Failed), and
   the Deployment immediately creates a replacement, which dies the
   same way: that loop IS the "pods keep vanishing" symptom.
3. The dead pods still carry the verdict in `status.reason` and
   `status.message`, naming the resource and the configured limit.
   The dead pods are the evidence; read one before sweeping them.

## Step 1: look at the graveyard

```bash
kubectl get pods -n batch
```

Expected: one Running (young) logwriter pod plus a trail of dead
ones; STATUS varies (`Evicted`, `ContainerStatusUnknown`, `Error`).
Dead pods piling up under a Deployment means something keeps killing
them AFTER they start.

## Step 2: read a dead pod's verdict

```bash
DEAD=$(kubectl get pods -n batch --field-selector=status.phase=Failed -o name | head -1)
kubectl get "$DEAD" -n batch -o jsonpath='{.status.reason}: {.status.message}{"\n"}'
```

Expected:

```
Evicted: Pod ephemeral local storage usage exceeds the total limit of containers 20Mi.
```

Everything is here: WHO (the kubelet, via eviction), WHAT
(ephemeral local storage), and the configured limit (20Mi). The app
legitimately writes ~60Mi, so 20Mi guarantees eviction every time.

## Step 3: record the reason

```bash
echo "Evicted" > /root/r3-3-reason.txt
```

One word, exactly as `status.reason` says.

## Step 4: raise the limit with real headroom

The app writes ~60Mi of data, but the limit also covers logs and the
writable layer, so give headroom: 200Mi limit, 100Mi request. Same
image, same command; only resources change.

```bash
kubectl patch deploy logwriter -n batch --type=json -p '[
  {"op":"replace","path":"/spec/template/spec/containers/0/resources/limits/ephemeral-storage","value":"200Mi"},
  {"op":"replace","path":"/spec/template/spec/containers/0/resources/requests/ephemeral-storage","value":"100Mi"}]'
kubectl rollout status deploy/logwriter -n batch --timeout=120s
```

Expected: rollout completes. Setting a limit barely above 60Mi would
be the half-fix that fails intermittently; the task's bar is
>=100Mi.

## Step 5: sweep the tombstones

Evicted pods are not garbage-collected promptly; the task says no
Failed pods may remain.

```bash
kubectl delete pods -n batch --field-selector=status.phase=Failed
```

The field selector deletes exactly the dead ones and cannot touch
the healthy pod (phase Running).

## Step 6: confirm the pod SURVIVES

```bash
kubectl get pods -n batch
```

Expected: one logwriter pod, Running, and still the SAME pod after a
30 second watch. Survival over time is the real proof; "reached
Ready once" was true during the broken state too, briefly.

## Step 7: prove it

```bash
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- "Pods run briefly then die, node fine, no OOM, logs innocent":
  read a DEAD pod's `status.reason`/`status.message`; eviction
  verdicts live there, not in logs or exit codes.
- emptyDir usage (no medium) + logs + writable layer count against
  the container's `ephemeral-storage` limit; the KUBELET evicts on a
  periodic scan.
- A Deployment replacing evicted pods forever is the "keeps
  vanishing" signature; the controller hides the symptom by retrying.
- Sweep tombstones with
  `kubectl delete pods --field-selector=status.phase=Failed`.
- Fix = realistic limit with headroom, request alongside; verify by
  watching the pod SURVIVE, not just turn Ready.
