# Q5 walkthrough: Gateway API with TLS termination and HTTP redirect

`solution.sh` runs the fix end to end; this file explains each step
and the reasoning behind every dictated field.

## The mental model first

Gateway API splits responsibilities across three layers and grades
you on putting each thing in its layer. The SECRET holds the
certificate material (type kubernetes.io/tls). The GATEWAY owns
listeners; a listener owns its port, protocol, hostname and, for
HTTPS, the TLS block (mode Terminate plus certificateRefs). An
HTTPROUTE never sees certificates; it only attaches UNDER a specific
listener via `parentRefs[].sectionName` and describes routing. The
sectionName is the whole trick of this task: the redirect route must
bind to the http listener ONLY, because bound to both it would
redirect already-https traffic to https in a loop.

## Step 1: create the TLS Secret

```bash
kubectl -n project-west create secret tls web-tls \
  --cert=/opt/course/5/web.crt --key=/opt/course/5/web.key
```

Expected: `secret/web-tls created`. `create secret tls` sets the type
to kubernetes.io/tls and the required tls.crt/tls.key keys for you;
building it as a generic secret fails the grader. The Gateway's
certificateRef will point at this name next.

## Step 2: create the Gateway with two listeners

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gateway
  namespace: project-west
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
  - name: https
    protocol: HTTPS
    port: 443
    hostname: "web.west.example.com"
    tls:
      mode: Terminate
      certificateRefs:
      - name: web-tls
EOF
```

Field by field: `gatewayClassName: nginx` is dictated; the `http`
listener is deliberately bare (HTTP on 80, it exists only so the
redirect route has something to attach to); the `https` listener
carries the hostname and the TLS block. `mode: Terminate` means the
Gateway decrypts and forwards plain HTTP to backends, and
`certificateRefs` names the Secret from step 1. The listener NAMES
(`http`, `https`) matter: routes reference them by sectionName.

## Step 3: route https traffic to the Service

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-route
  namespace: project-west
spec:
  parentRefs:
  - name: web-gateway
    sectionName: https          # only the TLS listener
  hostnames:
  - "web.west.example.com"
  rules:
  - backendRefs:
    - name: web
      port: 80
EOF
```

`sectionName: https` pins the route to the TLS listener only; without
it the route attaches to BOTH listeners and plain HTTP would reach
the backend instead of being redirected. The backend is Service `web`
port 80: TLS already ended at the listener, so the backend hop is
plain HTTP.

## Step 4: redirect plain HTTP, with no backends

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-redirect
  namespace: project-west
spec:
  parentRefs:
  - name: web-gateway
    sectionName: http           # only the plain listener
  rules:
  - filters:
    - type: RequestRedirect
      requestRedirect:
        scheme: https
        statusCode: 301
EOF
```

The rule has a RequestRedirect filter and NO backendRefs: a redirect
rule answers the request itself, nothing is forwarded. `scheme:
https` plus `statusCode: 301` is the dictated permanent redirect, and
`sectionName: http` is what prevents the loop described in the mental
model.

## Step 5: prove it

No Gateway controller is installed, so the grade is on the spec, not
live traffic:

```bash
kubectl -n project-west get gateway,httproute
bash lab.sh verify
```

Expected: `web-gateway`, `web-route` and `web-redirect` all listed,
and verify green on the Secret type, both listeners, both parentRefs
and the redirect filter.

## What to remember for the exam

- Layering: Secret holds certs, Gateway LISTENERS hold ports and TLS
  (Terminate + certificateRefs), HTTPRoutes hold routing and never
  touch certificates.
- `parentRefs[].sectionName: <listener-name>` attaches a route to ONE
  listener; omit it and the route binds to every compatible listener.
- An HTTP-to-HTTPS redirect is a rule with a RequestRedirect filter
  (scheme https, statusCode 301) and NO backendRefs, attached only to
  the http listener.
- `kubectl create secret tls <name> --cert=... --key=...` is the only
  quick way to get type kubernetes.io/tls right.
- The API group is `gateway.networking.k8s.io/v1` for Gateway and
  HTTPRoute; copy it from the docs, not from memory.
