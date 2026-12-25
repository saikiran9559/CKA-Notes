# Q16 walkthrough: canary by replica ratio behind one Service

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A Service selects pods by labels, nothing else: it does not care
which Deployment made them. If the Service selects ONLY `app=web`,
then ANY pod carrying that label joins its endpoints, and endpoints
share traffic roughly evenly. That is the whole plain-Service canary
pattern: both deployments carry the shared label, each adds its own
`track` label (which the Service ignores), and the traffic split
equals the endpoint split: 1 canary pod out of 4 total is ~25%.
Contrast with the other patterns in this series: Gateway weights
give exact percentages, blue-green gives an instant switch;
replica-ratio is the zero-infrastructure variant with coarse ratios.
Nothing existing gets modified; the canary is purely additive.

## Step 1: create the canary Deployment

```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-canary
  namespace: project-canary
spec:
  replicas: 1
  selector:
    matchLabels: {app: web, track: canary}
  template:
    metadata:
      labels:
        app: web             # joins the Service's selection
        track: canary        # distinguishes it from stable
    spec:
      containers:
      - name: web
        image: httpd:2-alpine
EOF
```

Field by field:

- Pod labels: `app: web` is the ticket into the Service's endpoint
  set; `track: canary` is extra metadata the Service ignores but
  humans and the stable/canary split rely on.
- The Deployment's OWN selector uses BOTH labels. This matters: if
  it selected only `app=web` it would try to adopt web-stable's pods
  too. Each deployment must select exactly its own pods.
- `replicas: 1` against stable's 3 is what makes the ratio ~25%.
- Image `httpd:2-alpine` so canary responses are distinguishable
  from stable's nginx.

The Service and web-stable are not touched, as the task demands.

## Step 2: wait for the canary and inspect the endpoints

```bash
kubectl rollout status -n project-canary deploy/web-canary --timeout=120s
kubectl get endpoints web -n project-canary
```

Expected: `deployment "web-canary" successfully rolled out`, then the
`web` endpoints listing FOUR addresses. The endpoint count is the
proof that the label trick worked: the Service picked up the canary
pod on its own, with zero changes to the Service object.

## Step 3: send 20 requests and see both page types

```bash
kubectl run q16-smoke --rm -i --image=busybox:1.36 --restart=Never --quiet \
  -- sh -c 'for i in $(seq 20); do wget -qO- -T2 web.project-canary 2>/dev/null | head -1; done' \
  | sort | uniq -c
```

Expected output like:

```
  14 <!DOCTYPE html>
   6 <html><body><h1>It works!</h1></body></html>
```

nginx (stable) answers its welcome page, httpd (canary) answers "It
works!". The counts hover around 15/5; kube-proxy balances randomly,
so do not expect exactly 25%, only that BOTH types appear. The
`--rm -i --restart=Never` combo gives a throwaway pod that cleans
itself up.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: canary deployment ready with the right labels and
image, 4 Service endpoints, Service and web-stable untouched, both
response types observed.

## What to remember for the exam

- Plain-Service canary = shared label in the Service selector, a
  distinguishing `track` label the Service ignores, and the ratio
  set purely by replica counts.
- Never widen or change the Service selector for a canary; the
  canary joins by carrying the existing selector's labels.
- Each Deployment's selector must match ONLY its own pods (include
  the track label there), or deployments fight over pods.
- Traffic share equals endpoint share, approximately; scale the
  canary deployment to shift the ratio, delete it to roll back.
- Quick in-cluster smoke test:
  `kubectl run tmp --rm -i --image=busybox:1.36 --restart=Never -- sh -c '...wget...'`
  against `<svc>.<namespace>`.
