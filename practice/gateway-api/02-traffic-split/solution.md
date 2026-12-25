# Scenario 02 walkthrough: Canary traffic split with HTTPRoute

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A traffic split lives INSIDE one HTTPRoute rule: `backendRefs` is a
LIST, and each entry takes a `weight`. One rule with two weighted
backends = a canary split. Two rules with one backend each = path
routing, a completely different thing, and the verifier explicitly
rejects it. Weights are relative shares, not percentages: 90/10
behaves identically to 9/1. When a task dictates the numbers, write
the dictated numbers. The Gateway `shop-gw` is given; the only
object you create is the route.

## Step 1: check what you were given

```bash
kubectl get gateway,svc -n canary
```

Expected: Gateway `shop-gw`, Services `shop-v1` and `shop-v2`, both
on port 80. This confirms the names you must reference and that
nothing else needs creating. The task forbids modifying any of them.

## Step 2: create the HTTPRoute with the weighted split

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop-route
  namespace: canary
spec:
  parentRefs:
  - name: shop-gw
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /shop
    backendRefs:
    - name: shop-v1
      port: 80
      weight: 90
    - name: shop-v2
      port: 80
      weight: 10
EOF
```

The dictated fields, one by one:
- `parentRefs: [name: shop-gw]`: attaches the route to the given
  Gateway; same namespace, so no namespace field.
- ONE entry under `rules`: the whole point. The split is expressed
  as one match with two backends, not two rules.
- `path.type: PathPrefix`, `value: /shop`: the single match the
  task dictates.
- Each backendRef carries its own `name`, `port` (required), and
  `weight`. 90 on shop-v1, 10 on shop-v2, exactly as asked: do not
  "simplify" to 9/1 even though the behavior is the same, because
  graders compare the literal numbers.

## Step 3: read back the structure

```bash
kubectl get httproute shop-route -n canary -o yaml | grep -A8 backendRefs
```

Expected: both backends with their weights under a SINGLE
backendRefs list. This is the self-check for the one trap in this
task: if you see two `- matches:` entries, you wrote path routing
and the "exactly one rule" check will fail.

## Step 4: prove it

```bash
bash lab.sh verify
```

Expected: all green: attached to shop-gw, exactly one rule,
PathPrefix /shop, backends shop-v1:90 and shop-v2:10 in one rule
(order does not matter), both on port 80. No controller runs here,
so there is no live traffic to watch; the spec is the graded
artifact.

## What to remember for the exam

- Canary split = ONE rule, MANY weighted backendRefs. Two rules is
  path routing, not a split; that distinction is graded.
- `weight` sits on each backendRef, next to name and port. Port is
  required on every backendRef.
- Weights are relative, not percentages (90/10 == 9/1), but always
  write the numbers the task dictates.
- Backend order inside the list does not matter; the rule count and
  the name:weight pairs do.
- apiVersion stays `gateway.networking.k8s.io/v1`; pull the skeleton
  from the kubernetes.io Gateway docs and edit.
