# Scenario 01 walkthrough: Expose an app through Gateway + HTTPRoute

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Gateway API is three objects in a strict relationship. GatewayClass
says WHICH controller implements things (given here, like a
StorageClass). Gateway is the ENTRY POINT: it names its class and
declares listeners (name, protocol, port). HTTPRoute carries the
RULES: it attaches ITSELF to a Gateway via parentRefs, filters by
hostnames, and matches paths that point at backendRefs (a Service
plus a required port). The route attaches to the gateway, never the
reverse: the Gateway spec contains no route list. On the exam you do
not write this from memory: kubernetes.io, search "gateway", the
Concepts page has copyable examples for both kinds.

## Step 1: create the Gateway

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main-gw
  namespace: gw-demo
spec:
  gatewayClassName: nginx-class
  listeners:
  - name: http
    protocol: HTTP
    port: 80
EOF
```

Field by field, everything is dictated and graded:
- `apiVersion: gateway.networking.k8s.io/v1`: NOT a core API group;
  misspelling this is the first failure mode.
- `gatewayClassName: nginx-class`: binds to the GIVEN class; you
  never create or modify the class.
- The listener's `name: http` is REQUIRED by the API, not
  decoration; `protocol: HTTP` and `port: 80` complete the triple
  the verifier reads individually.

## Step 2: create the HTTPRoute attached to it

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-route
  namespace: gw-demo
spec:
  parentRefs:
  - name: main-gw
  hostnames:
  - "www.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: web-svc
      port: 80
EOF
```

Why each part:
- `parentRefs: [name: main-gw]`: this is HOW a route attaches. Same
  namespace as the Gateway, so no namespace field needed.
- `hostnames`: a list; the task dictates exactly one entry.
- `path.type: PathPrefix`: the two valid types are `PathPrefix` and
  `Exact`, and the value is CASE SENSITIVE: `pathprefix` is
  rejected.
- `backendRefs`: the backend is Service `web-svc` and `port` is
  REQUIRED on a backendRef, unlike some Service shorthands.

## Step 3: look at what you built, and do not panic at the status

```bash
kubectl get gateway,httproute -n gw-demo
```

Expected: both objects exist, and the Gateway shows
`Programmed: False` or Unknown. That is CORRECT here: no controller
implementing nginx-class is installed, so nothing will ever program
the listener. The task text says this is expected; the grading reads
the SPEC, not the status. Chasing that status would burn exam time
on a non-problem.

## Step 4: prove it

```bash
bash lab.sh verify
```

Expected: nine greens covering the class name, all three listener
fields, the parentRef, hostname, path match, backend name, and
backend port.

## What to remember for the exam

- Three-object chain: GatewayClass (controller) <- Gateway
  (listeners) <- HTTPRoute (parentRefs + rules). Routes attach to
  gateways via parentRefs, never the other way.
- apiVersion for both Gateway and HTTPRoute:
  `gateway.networking.k8s.io/v1`.
- Listener needs all three: name, protocol, port. backendRefs need
  name AND port. Path type is `PathPrefix`/`Exact`, exact casing.
- Pull the YAML from the kubernetes.io Gateway concepts page and
  edit names; do not type it from memory.
- A Gateway stuck not-Programmed with no controller installed is
  expected, not a bug to fix.
