# Drill 7 walkthrough: Pod stuck in CreateContainerConfigError

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Pod statuses are a decoder ring, and this one decodes cleanly:
`ImagePullBackOff` means the IMAGE cannot be fetched,
`CrashLoopBackOff` means the PROCESS starts and then dies, and
`CreateContainerConfigError` means the container was never created
at all because a referenced ConfigMap or Secret (or a key inside
one) does not exist. No process ever ran, so logs are empty and
useless here; the EVENT on the pod names the missing object
verbatim. The second half of the lesson: once you create the
missing object, the kubelet retries container creation on its own
every few seconds. No rollout, no pod delete, no restart needed,
and the task explicitly forbids touching the Deployment anyway.

## Step 1: read the status, pick the right tool

```bash
kubectl get pods -n project-bill
```

Expected: both `billing` pods show `CreateContainerConfigError`,
RESTARTS 0. Zero restarts plus this status means do NOT reach for
`kubectl logs`; there was never a process to log. The information
lives in events, so `describe` is the next move.

## Step 2: let the event name the missing object

```bash
POD=$(kubectl get pods -n project-bill -l app=billing -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-bill describe pod "$POD" | grep -io 'configmap "[^"]*" not found' | head -1
```

Expected:

```
configmap "billing-config" not found
```

The kubelet tells you the exact object and name. That string IS the
answer to part 1, so write it down where the task wants it:

```bash
echo "billing-config" > /opt/course/r7/missing.txt
```

## Step 3: create the ConfigMap with the dictated keys

```bash
kubectl -n project-bill create configmap billing-config \
  --from-literal=CURRENCY=EUR --from-literal=ROUNDING=bankers
```

The name must be `billing-config` (what the Deployment's
`envFrom.configMapRef` references, and what the event named), and
the two keys are dictated by the app: `CURRENCY=EUR` and
`ROUNDING=bankers`. Imperative `create configmap --from-literal` is
the fastest correct path; no YAML needed for a flat key-value map.

## Step 4: wait, do not rollout

```bash
kubectl -n project-bill wait --for=condition=Available deploy/billing --timeout=120s
kubectl get pods -n project-bill
```

Expected: within about 30 seconds the SAME pods flip to `Running`,
and the Deployment reports Available. This is the trap the drill is
built around: running `kubectl rollout restart` here would create
new pods and bump the Deployment's generation, and the grader
checks the generation is UNCHANGED. The kubelet retries the failed
container creation periodically; once the ConfigMap exists, the
retry succeeds inside the existing pod sandboxes.

## Step 5: prove it

```bash
kubectl -n project-bill exec deploy/billing -- sh -c 'echo $CURRENCY'   # EUR
bash lab.sh verify
```

Expected: `EUR` from a live pod (the env actually landed, not just
the object existing), then 6/6 green from the grader.

## What to remember for the exam

- Memorize the status decoder: CreateContainerConfigError = missing
  ConfigMap/Secret reference. Go straight to `describe` events; logs
  are empty because no process ever started.
- The event names the missing object verbatim: 'configmap
  "billing-config" not found'. Never guess the name, read it.
- After creating the missing object, WAIT. The kubelet retries
  container creation by itself; a rollout restart is unnecessary and
  can fail you when the task says "do not modify the Deployment".
- `kubectl create configmap <name> --from-literal=K=V
  --from-literal=K2=V2` beats writing YAML for flat key-value data.
- Prove env wiring from inside a pod (`exec ... echo $VAR`), not
  just by the object existing; graders and real apps care about the
  live value.
