# Q2 walkthrough: CrashLoopBackOff forensics

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

CrashLoopBackOff is not an error, it is a SCHEDULE: the container
exits, the kubelet restarts it with growing back-off delays. The
actual error is whatever the process printed before exiting, so the
logs of the LAST attempt are the whole investigation. If the
container happens to be mid-restart when you ask, `--previous` reads
the last TERMINATED attempt instead. Here the app itself names the
fix in its FATAL line (a missing env var), and `kubectl set env`
patches the Deployment template, which rolls out fresh pods that
start clean.

## Step 1: confirm the symptom

```bash
kubectl -n project-pay get pods
```

Expected: the `payment` pods in `CrashLoopBackOff` with RESTARTS
climbing. The pods are scheduled and the image pulls fine; the
process inside dies. That points at the logs, not at events.

## Step 2: read the crash logs

```bash
POD=$(kubectl get pods -n project-pay -l app=payment -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-pay logs "$POD"
# if the container is mid-flight, read the last terminated attempt:
kubectl -n project-pay logs "$POD" --previous
```

Expected, on stderr of the crashed attempt:

```
FATAL: required env PAYMENT_GATEWAY_TOKEN is not set, refusing to start
```

The log line itself names both the root cause (missing
`PAYMENT_GATEWAY_TOKEN`) and, combined with the task, the fix.
`kubectl describe pod` would confirm it: Last State: Terminated,
Exit Code 1.

## Step 3: capture the FATAL line into the answer file

```bash
kubectl -n project-pay logs "$POD" 2>/dev/null | grep FATAL > /opt/course/2/fatal.txt \
  || kubectl -n project-pay logs "$POD" --previous 2>/dev/null | grep FATAL > /opt/course/2/fatal.txt
cat /opt/course/2/fatal.txt
```

Expected: the single FATAL line in the file. The `||` fallback covers
the timing race: if the current attempt has not logged yet, the
previous terminated one has.

## Step 4: set the env var on the Deployment

```bash
kubectl -n project-pay set env deploy/payment PAYMENT_GATEWAY_TOKEN=tok-live-4242
```

Expected: `deployment.apps/payment env updated`. This edits the POD
TEMPLATE, not a live pod, so the Deployment controller rolls out new
ReplicaSet pods with the variable baked in. Patching a running pod
would be impossible anyway (env is immutable on live pods) and would
not survive a restart.

## Step 5: watch the rollout replace the crashers

```bash
kubectl rollout status -n project-pay deploy/payment --timeout=120s
kubectl get pods -n project-pay
```

Expected: `deployment "payment" successfully rolled out`, then 2/2
pods Running with RESTARTS at 0. The new pods are NEW objects; the
old crash-looping ones are gone, so no restart count carries over.

## Step 6: prove it

```bash
cat /opt/course/2/fatal.txt
kubectl get pods -n project-pay    # 2/2 Running, 0 restarts
bash lab.sh verify
```

## What to remember for the exam

- CrashLoopBackOff = read the logs first; `logs deploy/<name>` picks
  a pod for you, `--previous` reads the last terminated attempt.
- The FATAL/panic line usually names the missing config exactly;
  grep for it instead of eyeballing.
- `kubectl set env deploy/<name> KEY=value` is the fastest correct
  way to add an env var: template change + rollout in one command.
- Fix the DEPLOYMENT, never the pod: pod-level fixes die with the
  pod and the grader checks the template.
- Fresh pods from a rollout start with RESTARTS 0; if restarts keep
  climbing after your fix, the fix was wrong.
