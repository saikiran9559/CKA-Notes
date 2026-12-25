# Drill 6 walkthrough: OOMKilled and the honest fix

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Exit code 137 is 128 + 9: the process died from SIGKILL, and when a
container exceeds its memory limit it is the kernel's OOM killer
sending it, not a bug in the app. That is why the logs look clean,
the devs are right, and the restarts keep climbing anyway. The
evidence does NOT live in the pod's current state (which says
Running between kills); it lives in
`lastState.terminated: reason OOMKilled, exitCode 137`. The fix for
an app with a genuine ~200MB working set is honest sizing: a request
the scheduler can plan with and a limit above the real peak.
Deleting the limits also stops the kills but removes the protection
and is graded as wrong.

## Step 1: look at the symptom

```bash
kubectl get pods -n project-mem
```

Expected: the `cache-warmer` pod with RESTARTS climbing (and often
`CrashLoopBackOff`). STATUS alone does not say why; next question is
how the container last died.

## Step 2: find the kill reason in lastState

```bash
POD=$(kubectl get pods -n project-mem -l app=cache-warmer -o jsonpath='{.items[0].metadata.name}')
kubectl get pod "$POD" -n project-mem \
  -o jsonpath='{.status.containerStatuses[0].lastState.terminated.reason}' \
  > /opt/course/r6/reason.txt
kubectl get pod "$POD" -n project-mem \
  -o jsonpath='{.status.containerStatuses[0].lastState.terminated.exitCode}' \
  > /opt/course/r6/exit-code.txt
cat /opt/course/r6/reason.txt; echo; cat /opt/course/r6/exit-code.txt; echo
```

Expected: `OOMKilled` and `137`. `kubectl describe pod` shows the
same under "Last State: Terminated", but jsonpath writes the exact
API strings the grader wants, no formatting noise. OOMKilled plus
clean logs confirms the kernel killed it: the container's memory
limit is too small for a 200MB cache, so the fix is resources, not
code.

## Step 3: set honest memory values, keep cpu untouched

```bash
kubectl -n project-mem set resources deploy cache-warmer \
  --requests=cpu=50m,memory=256Mi \
  --limits=cpu=200m,memory=512Mi
```

The task dictates memory request `256Mi` (admits the 200MB working
set honestly so the scheduler places it on a node that can hold it)
and limit `512Mi` (headroom above the real peak). The cpu values
`50m`/`200m` are the Deployment's EXISTING values, re-stated to be
explicit and safe; the grader checks they are unchanged, so never
pass `--requests=memory=...` style flags blindly without knowing
what the tool preserves.

## Step 4: wait for the rollout

```bash
kubectl rollout status -n project-mem deploy/cache-warmer --timeout=120s
kubectl get pods -n project-mem
```

Expected: `deployment "cache-warmer" successfully rolled out` and a
fresh pod 1/1 Running. `set resources` edits the pod template, so a
new ReplicaSet rolls out; the old crashing pod is replaced rather
than healed in place.

## Step 5: confirm it STAYS running

```bash
kubectl get pods -n project-mem
# wait ~20s, run again: RESTARTS must not move
kubectl get pods -n project-mem
```

The acceptance criterion is a stable restart counter, not a one-off
Running. The verifier samples the counter twice 20 seconds apart;
do the same before calling it done.

## Step 6: prove it

```bash
bash lab.sh verify
```

Expected: all checks green, including "cpu request untouched",
"cpu limit untouched" and "restart counter stable".

## What to remember for the exam

- 137 = 128 + SIGKILL = OOM killer when paired with reason
  OOMKilled; clean application logs are the tell that the kernel,
  not the app, did the killing.
- The death evidence lives in
  `.status.containerStatuses[0].lastState.terminated`, not in the
  current state; describe shows it as "Last State: Terminated".
- `kubectl set resources deploy ...` is the fastest way to change
  requests/limits; re-state values you must not change.
- Removing limits "fixes" OOM kills but is the lazy non-answer;
  size requests to the working set and limits above the peak.
- Running once is not fixed; watch the RESTARTS column over time
  before moving to the next question.
