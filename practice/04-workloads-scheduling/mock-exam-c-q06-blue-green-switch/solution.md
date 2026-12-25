# Q6 walkthrough: blue-green cutover by Service selector

`solution.sh` runs the fix end to end; this file explains each step
and WHY the ordering is the whole point.

## The mental model first

A Service forwards to whatever pods match its selector, re-evaluated
continuously through EndpointSlices. Blue-green means: run BOTH
versions at full strength, then move the selector. The cutover is one
label edit, instant for new connections, and rollback is the same
edit in reverse, with zero pod churn. Contrast with a rolling update,
which mutates one Deployment in place and cannot be undone instantly.
The discipline being graded: green must be 2/2 ready BEFORE the
selector moves (otherwise the Service points at not-ready pods and
serves errors), and blue stays untouched afterwards as the rollback
target.

## Step 1: see what blue looks like today

```bash
kubectl -n project-colors get deploy,svc,pods --show-labels
```

Expected: Deployment `web-blue` 2/2 with pods labeled
`app=web,version=blue`, and Service `web` selecting exactly those
labels. The green Deployment must copy the `app=web` label and change
only `version`, so the Service can address either color.

## Step 2: create the green Deployment

```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-green
  namespace: project-colors
spec:
  replicas: 2
  selector:
    matchLabels: {app: web, version: green}
  template:
    metadata:
      labels: {app: web, version: green}
    spec:
      containers:
      - name: web
        image: httpd:2-alpine
EOF
```

Reasoning per dictated field:

- `replicas: 2`: green must match blue's capacity before taking
  traffic; that is what makes the cutover safe.
- pod labels `app: web, version: green`: `app=web` keeps it
  addressable by the shared Service, `version: green` is the switch
  key. The Deployment's own `matchLabels` must include both so it
  never adopts blue's pods.
- `image: httpd:2-alpine`: the new version; it answers with
  "It works!" which is how you prove the cutover visually.

## Step 3: gate: wait for green to be fully ready

```bash
kubectl rollout status -n project-colors deploy/web-green --timeout=120s
```

Expected: `deployment "web-green" successfully rolled out`. Do NOT
touch the Service before this returns. If green were 0/2 when the
selector moved, the Service would have zero endpoints and every
request would fail. This ordering IS the blue-green pattern.

## Step 4: the cutover: one selector patch

```bash
kubectl -n project-colors patch svc web \
  -p '{"spec":{"selector":{"app":"web","version":"green"}}}'
```

Expected: `service/web patched`. Note the patch supplies the WHOLE
selector map; a strategic merge on `selector` replaces keys you
include but keeps ones you omit, so always state both labels to avoid
a selector that matches both colors.

## Step 5: prove traffic moved

```bash
kubectl get endpoints web -n project-colors
kubectl run q6-check --rm -i --image=busybox:1.36 --restart=Never --quiet \
  -- wget -qO- -T 3 web.project-colors | head -2
```

Expected: the endpoints list now shows exactly the two green pod IPs
(compare with `kubectl get pods -l version=green -o wide` if unsure),
and the wget output contains `It works!`, the httpd default page,
instead of the nginx welcome page. That is end-to-end proof: selector
-> endpoints -> actual response.

## Step 6: leave blue alone

```bash
kubectl -n project-colors get deploy web-blue
```

Expected: still 2/2. Do not scale it down or delete it; the task
requires instant rollback capability, which would be:
`kubectl -n project-colors patch svc web -p '{"spec":{"selector":{"app":"web","version":"blue"}}}'`.

## Step 7: prove it

```bash
bash lab.sh verify
```

All checks green: green Deployment ready with dictated labels and
image, Service selecting green only, httpd response, blue untouched.

## What to remember for the exam

- Blue-green = both versions at full replicas, Service selector is
  the switch. Cutover and rollback are selector patches, never
  `kubectl set image`.
- Order is graded: new version fully ready (rollout status) BEFORE
  the selector moves.
- When patching a selector, always send the complete selector map,
  not just the changed key.
- Verify a cutover with `kubectl get endpoints <svc>`: the IPs must
  equal the new color's pod IPs only.
- A quick in-cluster HTTP test:
  `kubectl run tmp --rm -i --image=busybox:1.36 --restart=Never -- wget -qO- <svc>.<ns>`.
