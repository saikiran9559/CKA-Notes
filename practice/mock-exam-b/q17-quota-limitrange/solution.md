# Q17 walkthrough: pods silently missing, ResourceQuota and LimitRange

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A ResourceQuota that limits requests/limits makes those fields
MANDATORY for every pod in the namespace: pods without them are
rejected at ADMISSION, before the scheduler ever sees them. That is
why the symptom is so quiet: no Pending pods, no Deployment error,
the pods simply never exist. The rejection is recorded on the
REPLICASET as FailedCreate events, because the ReplicaSet is the
controller whose create calls are being refused. A LimitRange closes
the gap without touching any workload: its `defaultRequest` and
`default` values are injected into containers that do not set their
own, at pod CREATION time. One last wrinkle: the ReplicaSet retries
failed creates with growing backoff, so after the fix you either wait
or force an instant retry.

## Step 1: see the silent failure

```bash
kubectl -n project-limited get deploy,rs,pods
```

Expected: deploy `worker` 0/3, the ReplicaSet with DESIRED 3 but
CURRENT 0, and no pods at all. Nothing Pending rules out the
scheduler; a controller is failing to CREATE. The ReplicaSet owns pod
creation, so its events are the next stop.

## Step 2: find the rejection on the ReplicaSet

```bash
kubectl -n project-limited describe rs
```

Expected, under Events: `FailedCreate` with
`forbidden: failed quota: limited-quota: must specify limits.cpu for:
worker; limits.memory; requests.cpu; requests.memory`. Root cause
found: the quota demands requests/limits, the worker containers
declare none, admission refuses every pod.

## Step 3: capture the reason

```bash
kubectl -n project-limited describe rs \
  | grep -m1 'failed quota\|must specify' > /opt/course/17/reason.txt \
  || kubectl -n project-limited get events \
       | grep -m1 'FailedCreate' > /opt/course/17/reason.txt
cat /opt/course/17/reason.txt
```

Expected: the single failure line in the file. The fallback grep on
namespace events covers the case where the describe output formats
the message differently; either way the file names the quota
rejection, which is what the grader checks.

## Step 4: create the LimitRange with the dictated defaults

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: LimitRange
metadata:
  name: lr-defaults
  namespace: project-limited
spec:
  limits:
  - type: Container
    defaultRequest:            # injected into .resources.requests
      cpu: 100m
      memory: 64Mi
    default:                   # injected into .resources.limits
      cpu: 200m
      memory: 128Mi
EOF
```

Field by field: `type: Container` scopes the defaults to containers;
`defaultRequest` becomes `.resources.requests` (cpu 100m, memory
64Mi) and `default` becomes `.resources.limits` (cpu 200m, memory
128Mi) on any container that does not set its own. The naming trap:
`default` means default LIMITS, not requests. The Deployment and the
quota both stay untouched, exactly as the task demands.

## Step 5: force an instant retry without editing the Deployment

```bash
kubectl -n project-limited delete rs -l app=worker
kubectl rollout status -n project-limited deploy/worker --timeout=120s
```

Expected: the Deployment controller recreates the ReplicaSet
immediately, its fresh create calls now pass admission with the
injected defaults, and rollout status ends with
`deployment "worker" successfully rolled out`. Why delete the RS: the
old one is deep in create backoff and might sit for minutes;
recreating it resets the clock. Deleting an RS owned by a Deployment
is safe and does not modify the Deployment object.

## Step 6: capture the quota usage after the fix

```bash
kubectl -n project-limited describe quota limited-quota | tee /opt/course/17/quota-after.txt
kubectl -n project-limited get pods -o custom-columns=NAME:.metadata.name,CPU_REQ:.spec.containers[0].resources.requests.cpu
```

Expected: Used now shows 300m requests.cpu, 192Mi requests.memory,
600m limits.cpu, 384Mi limits.memory (3 pods x the injected
defaults), and the custom-columns output shows 100m per pod, proving
the LimitRange did the injecting.

## Step 7: prove it

```bash
bash lab.sh verify
```

All checks green: reason.txt names the quota rejection, LimitRange
matches the dictated values, 3/3 Running with the Deployment
untouched, quota-after.txt reflects the usage.

## What to remember for the exam

- "Scaled up but zero pods, nothing Pending" = admission rejection;
  read `describe rs` Events (FailedCreate), not the scheduler.
- A quota on requests/limits makes those fields mandatory for every
  pod in the namespace; a LimitRange with defaults satisfies it
  without editing workloads.
- LimitRange naming trap: `default` = default limits,
  `defaultRequest` = default requests; both under `type: Container`.
- LimitRange applies at pod creation only; existing failures retry
  with backoff. Deleting the ReplicaSet (`delete rs -l app=...`)
  forces an instant retry and does not count as editing the
  Deployment.
- Capture requested evidence (reason, quota output) into the exact
  file paths; a correct fix with a missing file still loses points.
