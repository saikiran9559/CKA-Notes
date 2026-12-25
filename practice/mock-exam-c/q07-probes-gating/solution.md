# Q7 walkthrough: three probes gate a Service

`solution.sh` runs the fix end to end; this file explains each step
and WHY each probe does a different job.

## The mental model first

One probe per purpose, and they never overlap:

1. startupProbe: protects slow boots. While it has not passed,
   liveness and readiness are DISABLED. It gets up to
   failureThreshold x periodSeconds (here 30 x 2s = 60s) of grace.
2. livenessProbe: failure means the kubelet RESTARTS the container.
3. readinessProbe: failure means the pod is removed from (or never
   added to) Service endpoints. It NEVER restarts anything.

So a pod can be Running 0/1 forever: the container is alive (liveness
passing) but not ready (readiness failing), and its Service shows
zero endpoints. That exact state is what this task makes you build
and then fix at runtime, without touching the spec.

## Step 1: create the Pod and Service in one apply

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: gatekeeper
  namespace: project-gate
  labels:
    run: gatekeeper
spec:
  containers:
  - name: gatekeeper
    image: nginx:1-alpine
    startupProbe:
      httpGet:
        path: /
        port: 80
      periodSeconds: 2
      failureThreshold: 30
    livenessProbe:
      httpGet:
        path: /
        port: 80
      periodSeconds: 10
    readinessProbe:
      exec:
        command: ["cat", "/tmp/healthy"]
      periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: gatekeeper-svc
  namespace: project-gate
spec:
  selector:
    run: gatekeeper
  ports:
  - port: 80
    targetPort: 80
EOF
```

Reasoning per dictated field:

- startupProbe httpGet `/:80`, `periodSeconds: 2`,
  `failureThreshold: 30`: nginx answers HTTP as soon as it is up, so
  this passes quickly, but the 60s budget is the pattern for slow
  apps.
- livenessProbe httpGet `/:80`, `periodSeconds: 10`: if nginx stops
  answering, restart the container.
- readinessProbe exec `cat /tmp/healthy`, `periodSeconds: 5`: exits
  non-zero until the file exists, so the pod stays NotReady by
  design. The file is the runtime switch.
- label `run: gatekeeper` and the Service selector must match, or the
  endpoint demo cannot work at all.

## Step 2: observe Running but NOT Ready, record the endpoints

```bash
sleep 12
kubectl get pod gatekeeper -n project-gate
EP=$(kubectl get endpoints gatekeeper-svc -n project-gate \
  -o jsonpath='{.subsets[*].addresses[*].ip}' | wc -w | tr -d ' ')
echo "$EP" > /opt/course/7/endpoints-before.txt
echo "endpoints before: $EP"
```

Expected: `gatekeeper   0/1   Running`, and `endpoints before: 0`.
This is the key teaching moment: Running means the container process
is alive; READY is a separate, readiness-probe-driven condition, and
only READY pods become Service endpoints. The jsonpath counts the
ready addresses; NotReady pods sit in `notReadyAddresses` instead.

## Step 3: flip readiness the honest way

```bash
kubectl -n project-gate exec gatekeeper -- touch /tmp/healthy
echo "waiting for the readiness probe to pass..."
kubectl -n project-gate wait --for=condition=Ready pod/gatekeeper --timeout=60s
```

Expected: the wait returns within one probe period (5s) or so. We
create the file the probe checks instead of editing the probe away;
the grader explicitly rejects "made it ready by weakening the spec".
This is also the production pattern: the APP signals readiness, the
probe only reads it.

## Step 4: confirm the Service gained the endpoint

```bash
kubectl get endpoints gatekeeper-svc -n project-gate
```

Expected: one endpoint, the pod's IP on port 80. Readiness flipping
to true automatically adds the pod to the endpoints; no Service edit
happened at any point.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: three probes as dictated, `endpoints-before.txt`
contains 0, pod Ready, Service with one endpoint.

## What to remember for the exam

- Probe consequences: startup gates the other probes, liveness
  restarts, readiness only controls endpoint membership.
- "Running 0/1 with no endpoints" is a readiness story, never a
  liveness one; check the readinessProbe before anything else.
- Startup grace budget = failureThreshold x periodSeconds; liveness
  does not run until startup has passed once.
- exec readiness probes (`cat <file>`) give you a runtime on/off
  switch: touch the file to join the Service, remove it to drain.
- `kubectl wait --for=condition=Ready pod/X` is the clean way to
  block until a probe flip takes effect.
