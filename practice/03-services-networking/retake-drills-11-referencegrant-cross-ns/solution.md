# Drill 11 walkthrough: cross-namespace backendRef needs a ReferenceGrant

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

In Gateway API, a backendRef defaults to the route's OWN namespace;
pointing it elsewhere requires an explicit `namespace:` field AND
the consent of the target namespace. That consent is a
ReferenceGrant, and it lives where the TARGET lives (payments), not
where the route lives (shop): the owner of a resource decides who
may reference it. Without the grant the controller does not error
loudly; it sets ResolvedRefs=False with reason RefNotPermitted on
the route's status and the gateway serves 500. The grant permits the
REFERENCE only; NetworkPolicies still govern actual traffic.

## Step 1: create the HTTPRoute in shop

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: checkout
  namespace: shop
spec:
  parentRefs:
  - name: main
  hostnames:
  - "shop.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /pay
    backendRefs:
    - name: payments-api
      namespace: payments        # cross-namespace: needs the grant below
      port: 80
EOF
```

Every field is dictated: `parentRefs` names the existing Gateway
`main` (same namespace, so no namespace field needed THERE),
hostname `shop.example.com`, PathPrefix `/pay`, and the backendRef
with the explicit `namespace: payments`. Omitting that namespace
field would silently target a non-existent `payments-api` in shop.

## Step 2: watch it fail, and read WHY in the status

```bash
curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 \
  -H 'Host: shop.example.com' http://localhost:30080/pay
kubectl get httproute checkout -n shop \
  -o jsonpath='{range .status.parents[0].conditions[?(@.type=="ResolvedRefs")]}{.status} {.reason}{"\n"}{end}'
```

Expected:

```
500
False RefNotPermitted
```

The route attached fine; the controller just refuses to resolve a
cross-namespace backend nobody consented to. `RefNotPermitted` is
the exact signal that says: create a ReferenceGrant in the
backend's namespace.

## Step 3: create the ReferenceGrant in the TARGET namespace

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1beta1
kind: ReferenceGrant
metadata:
  name: allow-shop-routes
  namespace: payments            # lives in the TARGET namespace
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: shop
  to:
  - group: ""
    kind: Service
EOF
```

Direction check, because this is the part people invert: `from` is
who is referencing (HTTPRoutes in shop, group
gateway.networking.k8s.io), `to` is what they may reference here
(core-group Services, hence `group: ""`). The grant's own
`namespace: payments` is what makes it consent FROM payments. Note
the apiVersion: ReferenceGrant is still `v1beta1` while HTTPRoute
is `v1`.

## Step 4: retest through the gateway

```bash
curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 \
  -H 'Host: shop.example.com' http://localhost:30080/pay
kubectl get httproute checkout -n shop \
  -o jsonpath='{range .status.parents[0].conditions[?(@.type=="ResolvedRefs")]}{.status} {.reason}{"\n"}{end}'
```

Expected:

```
200
True ResolvedRefs
```

Only this NodePort curl with the Host header proves anything;
curling `payments-api.payments.svc.cluster.local` directly bypasses
the gateway and would "work" even with the grant missing.

## Step 5: prove it

```bash
kubectl get httproute -n shop
kubectl get referencegrant -n payments
bash lab.sh verify
```

Expected: all checks green, including ResolvedRefs=True and the 200.

## What to remember for the exam

- Cross-namespace backendRef = two edits: `namespace:` on the
  backendRef, plus a ReferenceGrant IN THE TARGET namespace. The
  grant lives where the referenced thing lives.
- `from` = {group gateway.networking.k8s.io, kind HTTPRoute,
  namespace <route's ns>}; `to` = {group "", kind Service}. Core
  group is the empty string, not "core".
- Diagnosis signal: gateway answers 500 and the route's
  ResolvedRefs condition says False / RefNotPermitted. Always read
  `kubectl describe httproute` status before touching YAML.
- ReferenceGrant grants the reference, not traffic; NetworkPolicy
  is a separate layer. And its apiVersion is v1beta1.
