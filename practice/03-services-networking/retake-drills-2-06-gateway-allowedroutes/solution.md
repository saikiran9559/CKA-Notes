# Drill 2-6 walkthrough: the route the Gateway refuses to adopt

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

In Gateway API, attachment is a handshake and the GATEWAY has the
veto. A listener's `allowedRoutes.namespaces.from` defaults to
`Same`: only routes in the gateway's own namespace may attach. A
route in another namespace can point its `parentRefs` at the gateway
all day; it is politely ignored and records the refusal in its own
status. Keep the two crossing knobs apart: route -> gateway crossing
is the listener's `allowedRoutes` (the gateway's knob); route ->
backend crossing is a ReferenceGrant (the target namespace's knob).
This drill is the first one; drill 11 was the second.

## Step 1: confirm the symptom precisely

```bash
curl -s -o /dev/null -w '%{http_code}\n' \
  -H 'Host: app.example.com' http://localhost:30080/
```

Expected: `404`. The listener ANSWERED, so the gateway and its data
plane are alive; 404 means no route matched. For a route the app
team swears is correct, "no route matched" means NOT ATTACHED.

## Step 2: ask the route why it is not attached

```bash
kubectl describe httproute web -n web-app
```

Expected in status conditions: `Accepted: False`, reason
`NotAllowedByListeners`. The route names the exact refusal. This is
the single most useful habit with Gateway API: the status conditions
on the ROUTE tell you which side rejected the handshake.

## Step 3: find the gateway-side setting that refuses it

```bash
kubectl get gateway shared -n infra -o yaml
```

Expected on the listener: `allowedRoutes.namespaces.from: Same` (or
absent, which defaults to Same). Root cause found: the gateway only
adopts routes from `infra`, and this route lives in `web-app`.

## Step 4: open the listener with LEAST privilege

The task demands `Selector`, not `All`: only consenting namespaces
get in.

```bash
kubectl patch gateway shared -n infra --type=json -p '[
  {"op":"replace","path":"/spec/listeners/0/allowedRoutes","value":
    {"namespaces":{"from":"Selector","selector":{"matchLabels":{"gateway-access":"granted"}}}}}]'
```

(`kubectl edit gateway shared -n infra` and writing the same YAML by
hand is equally fine.) `from: All` would also make the curl pass but
fails the task: it lets EVERY namespace attach, and the verifier
checks for Selector.

## Step 5: label the consenting namespace

```bash
kubectl label namespace web-app gateway-access=granted --overwrite
```

The selector alone matches nothing until a namespace carries the
label; both halves of the handshake are needed. Note the HTTPRoute
itself is never touched; it was never the problem.

## Step 6: watch the controller adopt the route

```bash
kubectl get httproute web -n web-app \
  -o jsonpath='Accepted: {.status.parents[0].conditions[?(@.type=="Accepted")].status}{"\n"}'
```

Expected within a few seconds: `Accepted: True`. Also visible in
`kubectl describe gateway shared -n infra`: the listener's
attachedRoutes count goes 0 -> 1.

## Step 7: prove it

```bash
curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 \
  -H 'Host: app.example.com' http://localhost:30080/
bash lab.sh verify
```

Expected: `200`, then all checks green.

## What to remember for the exam

- 404 from a live listener with a "correct" route = the route is not
  attached; check `kubectl describe httproute` status conditions
  first. `NotAllowedByListeners` names the cause outright.
- `allowedRoutes.namespaces.from` defaults to `Same`; cross-namespace
  routes need `Selector` (plus a namespace label) or `All`. Prefer
  Selector when the task says least privilege.
- Two different knobs: route->gateway attachment = listener
  allowedRoutes on the GATEWAY; route->backend crossing =
  ReferenceGrant in the BACKEND's namespace. Do not mix them up.
- The fix lives on the gateway side plus a consent label; the route
  cannot force itself in, so editing the HTTPRoute is wasted time.
- Adoption is visible twice: route Accepted=True and the gateway
  listener's attachedRoutes counter.
