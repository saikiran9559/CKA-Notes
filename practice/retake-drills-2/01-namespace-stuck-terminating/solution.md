# Drill 2-1 walkthrough: the namespace that refuses to die

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A namespace in `Terminating` is not stuck by itself; it is WAITING.
The namespace controller deletes everything inside, and only when
the namespace is empty does it remove the namespace's own
`kubernetes` finalizer. If one object inside carries a finalizer
whose controller no longer exists, that object's delete never
completes, the namespace never empties, and both wait forever. The
namespace's finalizer is therefore the SYMPTOM; the cause is always
some resource inside. Force-finalizing the namespace would skip the
wait and orphan the blocked object, which is why the task bans it.

## Step 1: ask the namespace what it is waiting for

```bash
kubectl get ns old-app -o yaml
```

Expected, in `status.conditions`:

```
NamespaceContentRemaining:   Some resources are remaining: configmaps. has 1 resource instances
SomeFinalizersRemain:        Some content in the namespace has finalizers remaining: example.com/release-guard
```

The namespace literally names the leftover TYPE (configmaps) and the
stuck FINALIZER. This is the fastest diagnosis path; do not skip it.

## Step 2: enumerate the survivors (the general method)

If the conditions were vague, this sweep finds every leftover of
every listable namespaced type:

```bash
kubectl api-resources --verbs=list --namespaced -o name \
  | xargs -n1 -I{} kubectl get {} -n old-app --ignore-not-found
```

Expected: a single line, configmap `release-lock`. One survivor is
holding the whole namespace hostage.

## Step 3: look at WHY the survivor will not go

```bash
kubectl get cm release-lock -n old-app -o yaml
```

Expected in metadata:

```yaml
deletionTimestamp: <some time ago>
finalizers:
- example.com/release-guard
```

The delete already ran (deletionTimestamp is set); the API server is
waiting for whoever owns `example.com/release-guard` to clear it.
That controller is gone, so nobody ever will. Root cause found.

## Step 4: record the blocker

```bash
echo "configmap/release-lock" > /root/r2-1-blocker.txt
```

Exact format `<resource>/<name>`, as the task asks.

## Step 5: clear the finalizer on the RESOURCE

```bash
kubectl patch configmap release-lock -n old-app --type=merge \
  -p '{"metadata":{"finalizers":null}}'
```

The moment the finalizer list is empty, the pending delete completes
instantly; no second `kubectl delete` is needed. Note the target:
the configmap, never the namespace.

## Step 6: watch the namespace finish on its own

```bash
kubectl get ns old-app
```

Within a few seconds: `Error from server (NotFound)`. The namespace
controller saw the namespace empty, removed the `kubernetes`
finalizer itself, and the namespace vanished. You fixed the cause;
the symptom cured itself.

## Step 7: prove it

```bash
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- Terminating namespace: read `status.conditions` FIRST; they name
  the remaining resource types and stuck finalizers directly.
- The enumeration one-liner: `kubectl api-resources --verbs=list
  --namespaced -o name | xargs -n1 -I{} kubectl get {} -n <ns>
  --ignore-not-found`.
- A set `deletionTimestamp` plus a non-empty `finalizers` list means
  "delete accepted, waiting on the finalizer"; clearing finalizers
  releases it immediately.
- Fix the resource inside, not the namespace object. Force-finalizing
  the namespace orphans objects and is the classic wrong answer.
- `kubectl patch ... --type=merge -p '{"metadata":{"finalizers":null}}'`
  works on any resource type.
