# Q14 walkthrough: the DaemonSet that refuses to update

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

DaemonSets have two update strategies. `RollingUpdate` (the default)
replaces pods automatically after a template change, throttled by
`maxUnavailable`/`maxSurge`. `OnDelete` RECORDS the template change
but touches nothing: existing pods only pick up the new template
when YOU delete them. That is a legitimate strategy for node agents
that must never restart unsupervised, but it looks exactly like a
broken rollout if you do not know to check it. The planted DS uses
OnDelete, so step 1's image update freezes on purpose; the graded
lesson is observing the freeze, explaining it, and then switching
the strategy so the controller finishes the job itself.

## Step 1: set the new image and watch nothing happen

```bash
kubectl -n project-agent set image ds/node-agent agent=busybox:1.37
sleep 15
NEW=$(kubectl get pods -n project-agent -l app=node-agent \
  -o jsonpath='{.items[*].spec.containers[0].image}' | tr ' ' '\n' | grep -c '1.37' || true)
echo "$NEW" > /opt/course/14/after-update.txt
echo "pods on the new image after update: $NEW (expected 0)"
```

Expected: `0`. The image command succeeded and the DS TEMPLATE now
says 1.37, yet after 15 seconds every running pod still reports
1.36. A Deployment would already be rolling; a DaemonSet staying
frozen after a template change points straight at its
updateStrategy. (The `|| true` keeps `grep -c` from killing the
script when it counts zero matches.)

## Step 2: confirm the cause

The hint command names it directly:

```bash
kubectl -n project-agent get ds node-agent -o jsonpath='{.spec.updateStrategy.type}'
```

Expected: `OnDelete`. Template updated, pods untouched until
manually deleted. The task wants automatic rollouts, so the strategy
itself is what must change.

## Step 3: switch to RollingUpdate with the dictated throttle

```bash
kubectl -n project-agent patch ds node-agent --type merge -p '
spec:
  updateStrategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 1
'
```

Expected: `daemonset.apps/node-agent patched`. `maxUnavailable: 1`
is the dictated throttle: at most one node loses its agent at a
time. The moment the strategy flips, the controller notices the
stale pods and starts replacing them; no image command needs to be
repeated because the template already carries 1.37 from step 1.

## Step 4: wait for the rollout and check every pod

```bash
kubectl -n project-agent rollout status ds/node-agent --timeout=180s
kubectl get pods -n project-agent -o jsonpath='{range .items[*]}{.metadata.name} {.spec.containers[0].image}{"\n"}{end}'
```

Expected: `daemon set "node-agent" successfully rolled out`, then one
line per pod, all showing `busybox:1.37`. `rollout status` blocks
until UP-TO-DATE equals DESIRED, which is the clean way to know the
DS is fully converged before verifying.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: `after-update.txt` contains 0, the strategy is
RollingUpdate with maxUnavailable 1, and every DS pod runs 1.37.

## What to remember for the exam

- A DaemonSet that ignores `set image` is almost always
  `updateStrategy: OnDelete`; check
  `.spec.updateStrategy.type` before suspecting anything else.
- OnDelete is by design: template changes are recorded, pods update
  only when manually deleted. Switching the strategy later makes the
  controller replace stale pods immediately, with no re-apply.
- The RollingUpdate throttle lives under
  `updateStrategy.rollingUpdate.maxUnavailable` (maxSurge also
  exists); patch with `--type merge` and a small YAML snippet.
- `kubectl rollout status ds/<name>` works for DaemonSets just like
  Deployments and is the reliable "wait until done".
- Counting pods on an image:
  jsonpath over `.spec.containers[0].image`, `tr` to lines, `grep -c`;
  remember `grep -c` exits nonzero on zero matches under `set -e`.
