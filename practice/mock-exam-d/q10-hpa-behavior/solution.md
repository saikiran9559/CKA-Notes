# Q10 walkthrough: HPA with scaling behavior rules

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

An HPA compares observed CPU utilization against a target, where
utilization percent is ALWAYS relative to the container's cpu
REQUESTS; no requests means `<unknown>` forever. The `behavior`
block (autoscaling/v2 only) throttles HOW the HPA moves between min
and max. By default scale-down waits 300 seconds and can then remove
many pods at once; the dictated rules replace that with "wait 120s
of stable low load, then shed at most 1 pod per minute" while
scale-up may add at most 2 pods per minute. Cautious down, brisk up
is the standard anti-flapping profile. `kubectl autoscale` can
create the metric part but has no flags for behavior, so this task
is written as YAML in one go.

## Step 1: write the autoscaling/v2 HPA with the behavior block

```bash
kubectl apply -f - <<'EOF'
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: api
  namespace: project-scale
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: api
  minReplicas: 2
  maxReplicas: 6
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 60
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 120
      policies:
      - type: Pods
        value: 1
        periodSeconds: 60
    scaleUp:
      policies:
      - type: Pods
        value: 2
        periodSeconds: 60
EOF
```

Field by field:

- `scaleTargetRef` names the Deployment `api`; apiVersion and kind
  belong to the TARGET, not the HPA.
- `minReplicas: 2` / `maxReplicas: 6` and the cpu metric with
  `type: Utilization`, `averageUtilization: 60`, all as dictated.
- `behavior.scaleDown`: `stabilizationWindowSeconds: 120` (how long
  low load must persist before shrinking) plus a `Pods` policy of
  value 1 per 60s (how fast it may shrink once allowed). Two
  different knobs; the task dictates both.
- `behavior.scaleUp`: only the `Pods` policy, value 2 per 60s; no
  stabilization window was asked for, so none is set.

Expected: `horizontalpodautoscaler.autoscaling/api created`.

## Step 2: wait for the first live metric sample

A new HPA shows `<unknown>` in TARGETS for roughly 30-90 seconds
until metrics-server delivers the first sample. Capturing the file
too early fails the "live percentage" criterion, so poll:

```bash
echo "waiting for the first metric sample (up to ~90s)..."
for i in $(seq 1 30); do
  CUR=$(kubectl get hpa api -n project-scale \
    -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' 2>/dev/null)
  [ -n "$CUR" ] && break
  sleep 5
done
```

The loop exits as soon as `.status.currentMetrics` carries a real
utilization number, which is exactly what TARGETS renders.

## Step 3: capture the answer file

```bash
kubectl get hpa -n project-scale | tee /opt/course/10/hpa.txt
```

Expected: one line for `api` with TARGETS like `cpu: 0%/60%` (a real
percentage, not `<unknown>`), MINPODS 2, MAXPODS 6, REPLICAS 2. The
`tee` shows it and writes the required file in one move.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: spec fields, both behavior blocks exactly as
dictated, and `hpa.txt` holding a live metric line.

## What to remember for the exam

- HPA utilization is relative to cpu REQUESTS; a target workload
  without requests shows `<unknown>` forever and no behavior tweak
  fixes that.
- `kubectl autoscale` cannot set `behavior`; anything beyond
  min/max/cpu-percent means writing autoscaling/v2 YAML (grab the
  skeleton from the docs page "configurable scaling behavior").
- stabilizationWindowSeconds (when scaling may start) and policies
  (how fast it may proceed) are separate controls; read the task to
  see which side gets which.
- Default scale-down stabilization is 300s; scale-up has effectively
  none. Tasks that mention "flapping" are pointing at the behavior
  block.
- After creating an HPA, wait out the `<unknown>` phase before
  capturing any graded output.
