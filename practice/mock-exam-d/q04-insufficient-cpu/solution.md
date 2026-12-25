# Q4 walkthrough: Pending Pod, nobody has that much CPU

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A Pod that requests more than any node's ALLOCATABLE capacity stays
Pending forever: no crash, no restarts, no error anywhere except the
Pod's own scheduling events. The scheduler re-evaluates periodically
and keeps politely answering "0/2 nodes are available". Two facts
drive the fix: the truth lives in `kubectl describe pod` under
Events, and CPU units matter, `100m` is 0.1 CPU while a bare `64`
means 64 whole CPUs. Because requests live in the Deployment's pod
TEMPLATE, fixing them rolls a new Pod automatically; you never edit
the Pending Pod itself.

## Step 1: confirm the symptom

```bash
kubectl -n project-size get pods
```

Expected: the `cruncher-xxx` pod is `Pending` with 0 restarts.
Pending plus zero restarts means the container never started, so logs
are useless; events are the only evidence. Describe it.

## Step 2: read the scheduling events and save the reason

```bash
POD=$(kubectl -n project-size get pods -l app=cruncher -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-size describe pod "$POD" | grep 'Insufficient cpu' | head -1 \
  > /opt/course/4/reason.txt
cat /opt/course/4/reason.txt
```

Expected content, something like:

```
Warning  FailedScheduling ... 0/2 nodes are available: 2 Insufficient cpu. ...
```

The task wants exactly this line in the answer file, so grep it
straight into place. "2 Insufficient cpu" means BOTH nodes lack the
CPU; compare the ask with what a node can give.

## Step 3: compare the request with node allocatable

```bash
kubectl get node node01 -o jsonpath='{.status.allocatable.cpu}'
```

Expected: 1 or 2 CPUs. The deployment requested 64 whole CPUs (a
"make it fast" request of `cpu: "64"`). No node in this cluster can
EVER satisfy that, so the Pod will never schedule; this is a
right-sizing fix, not a wait.

## Step 4: set the dictated requests and limits

The task dictates exact values and forbids simply deleting the
requests (the namespace policy requires them):

```bash
kubectl -n project-size set resources deploy cruncher \
  --requests=cpu=100m,memory=128Mi \
  --limits=cpu=500m,memory=256Mi
```

`set resources` edits the pod template in one shot, which both
satisfies the grader's exact values and triggers a rollout: the old
unschedulable Pod is replaced by a new one that fits comfortably on
either node.

## Step 5: watch the rollout land

```bash
kubectl -n project-size rollout status deploy/cruncher --timeout=120s
kubectl -n project-size get pods
```

Expected: the rollout completes and the new `cruncher` pod is
`1/1 Running`. The old Pending pod is gone; the Deployment, not you,
cleaned it up.

## Step 6: prove it

```bash
bash lab.sh verify
```

Expected: all checks green, reason.txt holds the FailedScheduling
line, requests and limits match the dictated values, 1/1 ready.

## What to remember for the exam

- Pending with 0 restarts means the scheduler, not the container;
  `kubectl describe pod` Events is the ONLY place the reason appears.
- Know the units cold: `100m` = 0.1 CPU, `64` = 64 CPUs. A request
  above every node's allocatable means Pending forever, not slow.
- Check capacity with `kubectl describe node | grep -A6 Allocatable`
  or the jsonpath `{.status.allocatable.cpu}`.
- `kubectl set resources deploy <name> --requests=... --limits=...`
  sets exact values faster and safer than an editor session.
- Fix the Deployment template, never the Pending Pod; the rollout
  replaces it automatically.
