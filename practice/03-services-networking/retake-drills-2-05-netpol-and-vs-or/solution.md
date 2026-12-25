# Drill 2-5 walkthrough: the NetworkPolicy AND/OR trap

`solution.sh` runs the build end to end; this file explains each
step and WHY one dash decides the whole exercise.

## The mental model first

Inside `ingress[].from`, each LIST ITEM is one peer. A single item
holding BOTH `namespaceSelector` and `podSelector` means one peer
with two conditions: AND. Two items (a `-` in front of each
selector) mean two independent peers: OR. With OR, the intruder pod
gets in because its POD label matches the second peer even though
its namespace matches nothing. One more rule this drill relies on:
the first policy that selects a pod flips that pod to default-deny
for the listed directions, so a single allow policy is enough; no
separate deny-all object is needed.

## Step 1: survey the field

```bash
kubectl get pod db -n backend -o wide --show-labels   # note the pod IP
kubectl get ns --show-labels                          # frontend has tier=frontend
kubectl get pods -n frontend --show-labels            # web: role=client, other: role=other
kubectl get pods -n intruder --show-labels            # web: role=client (!)
```

The intruder pod carries the RIGHT pod label in the WRONG namespace.
That is the pod your policy shape will be judged against. Note the
db pod IP for the tests later.

## Step 2: write the policy with ONE from item

```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: db-allow
  namespace: backend
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:          # ONE list item:
        matchLabels:
          tier: frontend
      podSelector:                # no dash here = same peer = AND
        matchLabels:
          role: client
    ports:
    - protocol: TCP
      port: 80
EOF
```

Field by field:
- `namespace: backend`: policies live with the pods they PROTECT,
  not with the clients.
- `spec.podSelector: app=db`: whom the policy applies to; this is
  also what switches db to default-deny ingress.
- `from`: ONE item. The dash sits before `namespaceSelector`;
  `podSelector` is indented UNDER the same item with no dash. A
  second dash before `podSelector` would turn this into OR and let
  the intruder in.
- `ports: TCP 80`: the allowance is port-scoped too.

## Step 3: test like the grader: the allowed client

```bash
DB_IP=$(kubectl get pod db -n backend -o jsonpath='{.status.podIP}')
kubectl exec -n frontend web -- wget -qO- -T 3 "http://$DB_IP" | head -2
```

Expected: nginx HTML. frontend/web matches BOTH conditions
(namespace tier=frontend AND pod role=client), so it passes.

## Step 4: test the two must-block cases

```bash
kubectl exec -n frontend other -- wget -qO- -T 3 "http://$DB_IP"
kubectl exec -n intruder web  -- wget -qO- -T 3 "http://$DB_IP"
```

Expected: both time out after 3 seconds. `frontend/other` has the
right namespace but the wrong pod label; `intruder/web` has the
right pod label but the wrong namespace. If the INTRUDER gets HTML,
you wrote OR: go back and remove the dash before `podSelector`.
Functional tests catch the dash mistake instantly; eyeballing YAML
often does not.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- One `from` item with both selectors = AND; two items = OR. The
  dash placement is the entire difference; the docs show both shapes
  side by side.
- Always test with a pod that would pass the OR version but fail the
  AND version (right pod label, wrong namespace); that is how you
  know which one you wrote.
- The first policy selecting a pod makes it default-deny for the
  listed policyTypes; no separate deny-all needed.
- Test with `wget -qO- -T 3 http://<pod-ip>`: HTML = allowed,
  timeout = blocked. Get IPs with `-o wide`.
- namespaceSelector matches NAMESPACE labels: check them with
  `kubectl get ns --show-labels`, not the pods.
