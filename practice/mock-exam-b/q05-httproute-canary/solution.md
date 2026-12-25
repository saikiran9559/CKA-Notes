# Q5 walkthrough: canary release with HTTPRoute weights

`solution.sh` runs the fix end to end; this file explains each step
and WHY each piece of the manifest looks the way it does.

## The mental model first

Gateway API splits traffic with WEIGHTS on backendRefs, and the
weights are PROPORTIONAL: each backend gets weight / sum(weights).
So 80/20, 8/2 and 4/1 all mean the same 80%/20% split. Three facts
decide this task:

1. Both backendRefs must sit in ONE rule. Two rules would each need
   their own match; traffic would be routed, not split.
2. `weight` defaults to 1 when unspecified; a single backend in a
   rule therefore gets 100%.
3. `weight: 0` keeps a backend configured but sends it zero traffic.
   The docs present that as the instant-rollback pattern: finish or
   abort a canary by editing one number, not by deleting backends.

No Gateway controller is installed here; the grader only reads the
spec, so get the YAML right and you are done.

## Step 1: see what already exists

```bash
kubectl -n project-neptune get gateway,svc
```

Expected: Gateway `main`, Services `web-v1` and `web-v2` on port 80.
This gives you every name the HTTPRoute must reference: the
parentRef (`main`) and the two backends. Nothing to create besides
the route itself.

## Step 2: create the canary HTTPRoute

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-canary
  namespace: project-neptune
spec:
  parentRefs:
  - name: main
  hostnames:
  - "web.neptune.example.com"
  rules:
  - backendRefs:
    - name: web-v1
      port: 80
      weight: 80
    - name: web-v2
      port: 80
      weight: 20
EOF
```

Field by field:

- `parentRefs: [name: main]` attaches the route to the Gateway; same
  namespace, so no `namespace:` key needed.
- `hostnames` carries the dictated `web.neptune.example.com`.
- ONE entry under `rules:`, holding BOTH backendRefs; that is what
  makes it a split. 80 and 20 sum to 100, giving 80%/20%.
- `port: 80` on each backendRef is required; Gateway API does not
  guess the Service port.

## Step 3: check what the API stored

```bash
kubectl get httproute web-canary -n project-neptune -o yaml | grep -A8 backendRefs
```

Expected: both backends under `rules[0].backendRefs` with weights
80 and 20. The grader checks the 4:1 PROPORTION, not the literal
numbers, but there is no reason not to use the obvious 80/20.

## Step 4: write the rollback manifest, do NOT apply it

```bash
cat > /opt/course/5/rollback.yaml <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-canary
  namespace: project-neptune
spec:
  parentRefs:
  - name: main
  hostnames:
  - "web.neptune.example.com"
  rules:
  - backendRefs:
    - name: web-v1
      port: 80
      weight: 100
    - name: web-v2
      port: 80
      weight: 0
EOF
```

Same route, one change: `web-v2` stays LISTED as a backend but gets
`weight: 0`, so it receives no traffic. That is the documented quick
rollback: flip one number back later to resume the canary. The task
says write it only; the verifier actually FAILS you if the live
route shows web-v2 at weight 0, because that proves you applied it.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: all green: route exists, attached to `main`, hostname set,
weights in 80/20 proportion in one rule, rollback.yaml keeps both
backends with web-v2 at 0, and the rollback was NOT applied.

## What to remember for the exam

- Traffic splitting = multiple backendRefs in ONE rule; weights are
  proportional (weight / sum), and an unset weight defaults to 1.
- `weight: 0` mutes a backend without removing it: the rollback /
  canary-finish pattern straight from the Gateway API guides.
- parentRefs attach a route to a Gateway by name; hostnames filter
  which requests the route serves.
- "Write a manifest to a file but do NOT apply it" is a real exam
  pattern; applying it anyway loses points, so use `cat >`, not
  `kubectl apply`.
