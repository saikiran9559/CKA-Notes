# Drill 14 walkthrough: Ingress with TLS to Gateway + HTTPRoute

`solution.sh` runs the fix end to end; this file explains each step
and WHY each dictated field lands where it does.

## The mental model first

Ingress mixed routing and TLS in one object; Gateway API splits them
by ownership. The GATEWAY is infrastructure: it owns listeners,
ports, hostnames and certificates. The HTTPROUTE is application
config: it owns hostnames, path matches and backends, and attaches
to the Gateway via `parentRefs`. There is NO certificate field
anywhere in HTTPRoute, by design; if you catch yourself looking for
one, the answer is always "put it on the Gateway listener". The
conversion is mechanical once you know the mapping:
`spec.tls[].secretName` -> listener `tls.certificateRefs[].name`,
`spec.tls[].hosts` and `rules[].host` -> listener `hostname` plus
route `hostnames`, `rules[].http.paths[]` -> route `rules[]`, and
`ingressClassName` -> `gatewayClassName`.

## Step 1: read what must be replicated

```bash
grep -E 'host|path:|secretName|name: store-' /opt/course/r14/old-ingress.yaml
```

Expected: host `store.example.com`, TLS secret `store-tls`, path `/`
to `store-web:80` and `/cart` to `store-cart:80`. These four facts
dictate every field in the two new objects; everything else is
boilerplate.

## Step 2: create the Gateway and HTTPRoute

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: store-gateway
  namespace: project-store
spec:
  gatewayClassName: nginx
  listeners:
  - name: https
    protocol: HTTPS
    port: 443
    hostname: "store.example.com"
    tls:
      mode: Terminate
      certificateRefs:
      - name: store-tls          # the EXISTING secret, reused as-is
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: store
  namespace: project-store
spec:
  parentRefs:
  - name: store-gateway
  hostnames:
  - "store.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: store-web
      port: 80
  - matches:
    - path:
        type: PathPrefix
        value: /cart
    backendRefs:
    - name: store-cart
      port: 80
EOF
```

Reasoning on the dictated fields:

- `gatewayClassName: nginx` replaces the Ingress class; the task
  names it, and it is how the Gateway binds to an implementation.
- Listener name `https`, protocol HTTPS, port 443, hostname
  `store.example.com`: all four are spelled out in the task, and the
  grader checks each one by jsonpath.
- `tls.mode: Terminate` plus `certificateRefs: [name: store-tls]`:
  this is the Ingress `spec.tls` block moved to its new home. You
  REUSE the existing secret; creating a new one would fail the
  "secret untouched" check.
- `parentRefs: [name: store-gateway]` attaches the route beneath the
  listener; without it the route binds to nothing.
- Two `rules` entries, each one match plus one backendRef, mirror the
  two Ingress paths 1:1. `PathPrefix` is the Gateway API spelling of
  Ingress `pathType: Prefix`.
- Nothing TLS-related appears on the route. The grader explicitly
  fails the drill if the HTTPRoute JSON contains `tls` or
  `certificateRef`.

## Step 3: delete the old Ingress

```bash
kubectl delete ingress store -n project-store
```

Expected: `ingress.networking.k8s.io "store" deleted`. The task asks
for a conversion, not a duplication; leaving the Ingress behind
fails verification. Do NOT touch the secret while cleaning up.

## Step 4: eyeball the result, then prove it

```bash
kubectl -n project-store get gateway,httproute
bash lab.sh verify
```

Expected: both objects listed, then all checks green: listener
HTTPS/443 with hostname, mode Terminate, certificateRef store-tls,
route parentRef and hostname, both path/backend pairs, no TLS on the
route, old Ingress gone, secret UID unchanged.

## What to remember for the exam

- TLS lives on the Gateway LISTENER (`tls.mode: Terminate` +
  `certificateRefs`), never on the HTTPRoute. There is no cert field
  on a route to find.
- Memorize the mapping: secretName -> certificateRefs, host ->
  listener hostname + route hostnames, paths -> rules/matches/
  backendRefs, ingressClassName -> gatewayClassName.
- Ingress `pathType: Prefix` becomes `path.type: PathPrefix` on the
  route match; the spelling differs.
- An HTTPRoute does nothing without `parentRefs` naming the Gateway.
- "Convert" means the old object gets DELETED and existing secrets
  get reused, not recreated.
