# Q11 walkthrough: broken rollout: inspect, undo, harden

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A Deployment rollout creates a NEW ReplicaSet and shifts pods over
under the RollingUpdate limits (defaults: maxSurge 25%, maxUnavailable
25%). When the new image cannot be pulled, the new ReplicaSet's pods
sit in ImagePullBackOff forever and the rollout is STUCK, but most
old pods keep running because maxUnavailable capped how many were
taken down. That mixed picture (some Running, some ImagePullBackOff)
is the signature of a bad rollout. `rollout undo` returns to the
previous revision; tightening the strategy to `maxUnavailable: 0`
means future bad rollouts never reduce ready capacity at all.

## Step 1: see the wreckage

```bash
kubectl -n project-release get pods
kubectl -n project-release rollout status deploy orders
```

Expected: a mix of Running pods and pods in ImagePullBackOff, and a
rollout status that hangs ("waiting for deployment ... new replicas
have been updated"). Two pod states from one Deployment means two
ReplicaSets: an old working one and a new broken one.

## Step 2: identify and record the broken image

The currently CONFIGURED image is the one failing, and it lives in
the Deployment spec, so read it from there instead of parsing pod
output:

```bash
kubectl -n project-release get deploy orders \
  -o jsonpath='{.spec.template.spec.containers[0].image}' \
  > /opt/course/11/bad-image.txt
cat /opt/course/11/bad-image.txt; echo
```

Expected: a tag that does not exist (check it against the Events in
`describe pod` if unsure). Record it BEFORE the undo: after step 3
the spec shows the good image again and the evidence is gone.

```bash
kubectl -n project-release rollout history deploy orders
```

Expected: two revisions; revision 2 is the broken one you are about
to leave.

## Step 3: roll back to the previous revision

```bash
kubectl -n project-release rollout undo deploy orders
kubectl -n project-release rollout status deploy orders --timeout=120s
```

Expected: `deployment "orders" successfully rolled out`. Undo without
`--to-revision` means "previous revision", which here is the working
image. The broken ReplicaSet scales to 0 and its ImagePullBackOff
pods disappear.

## Step 4: harden the strategy for future rollouts

```bash
kubectl -n project-release patch deploy orders --type merge -p '
spec:
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
'
kubectl -n project-release rollout status deploy orders --timeout=120s
```

Reasoning on the two numbers:

- `maxUnavailable: 0`: the Deployment may never go below the desired
  ready count; a future bad image blocks the rollout without costing
  any serving capacity.
- `maxSurge: 1`: one extra pod at a time is allowed above desired,
  so the rollout can still make progress despite maxUnavailable 0
  (both zero would deadlock and the API rejects it).

The strategy block only applies to FUTURE rollouts; it does not
re-roll anything now, which is why the status returns immediately.

## Step 5: confirm the end state

```bash
kubectl -n project-release get deploy orders -o wide
kubectl -n project-release get pods
```

Expected: `3/3` ready on the working image, no ImagePullBackOff pods
left; the broken ReplicaSet exists but at 0 replicas, which is fine.

## Step 6: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green: bad-image.txt content, working image,
3/3 ready, the strategy values, and no broken pods remaining.

## What to remember for the exam

- Mixed Running + ImagePullBackOff under one Deployment = stuck
  rollout; the RollingUpdate defaults protected the old pods.
- Capture evidence (the bad image) BEFORE `rollout undo` rewrites
  the spec back to the good one.
- `kubectl rollout undo` goes to the previous revision; add
  `--to-revision=N` only when history shows you need a specific one.
- `maxUnavailable: 0` + `maxSurge: 1` is the safe-rollout combo;
  maxSurge and maxUnavailable cannot both be 0.
- Strategy changes affect future rollouts only; they never touch the
  pods that are already running.
