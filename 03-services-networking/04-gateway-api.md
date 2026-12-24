# Gateway API: GatewayClass, Gateway, HTTPRoute, ReferenceGrant

When it shows up: "create a Gateway and route host X path Y to
Service Z", "fix the HTTPRoute that returns 500", "route to a backend
in another namespace", or migrating an Ingress to Gateway API. Always
YAML, no imperative commands. Docs: search "gateway api" on
kubernetes.io; the concepts page has copy-paste examples for all
three objects.

## The model: Ingress split by persona

Ingress put infrastructure, TLS, and routing in one object. Gateway
API splits them along ownership lines, chained by name references:

GatewayClass <- Gateway <- HTTPRoute -> Service

| Object | Persona | Scope | Question it answers |
|---|---|---|---|
| GatewayClass | infra provider | CLUSTER | which controller implementation? |
| Gateway | cluster operator | namespaced | where does traffic enter? ports, protocols, certs |
| HTTPRoute | app developer | namespaced | which requests go to which Service? |
| ReferenceGrant | target ns owner | namespaced | may namespace X reference things here? |

Memory hook: only GatewayClass is cluster-scoped (like StorageClass,
IngressClass). Everything else is namespaced.

## GatewayClass (cluster-scoped)

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: nginx
spec:
  controllerName: gateway.nginx.org/nginx-gateway-controller
```

`controllerName` is the binding: a controller only reconciles
GatewayClasses carrying ITS name. Wrong/fake controllerName = every
object downstream is stored by the API server but nothing ever
happens, no status, no data plane, no errors. You normally never
write one; installing an implementation (NGINX Gateway Fabric,
Istio, Envoy Gateway, Cilium) ships it.

## Gateway (namespaced)

A request for an actual proxy/load balancer. The controller
provisions the data plane and writes the reachable address into
`status.addresses`.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main
  namespace: shop
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    hostname: "shop.example.com"   # optional; restricts Host/SNI
  - name: https
    protocol: HTTPS
    port: 443
    hostname: "*.example.com"
    tls:
      mode: Terminate              # or Passthrough
      certificateRefs:
      - name: example-com-tls      # kubernetes.io/tls Secret
    allowedRoutes:
      namespaces:
        from: Same                 # Same (default) | All | Selector
```

A LISTENER is one "ear": port + protocol + optional hostname, each
with its own `tls` and `allowedRoutes`. One Gateway, many listeners.

- `allowedRoutes.namespaces.from` controls WHICH namespaces' routes
  may attach: `Same` (default), `All`, or `Selector` with a label
  selector. This is the route-to-gateway trust knob.
- A route only attaches if its `hostnames` intersect the listener's
  `hostname`.

## TLS lives on the LISTENER, not the route

- `mode: Terminate` (common): gateway holds the cert via
  `certificateRefs` -> TLS Secret, decrypts, forwards plain HTTP.
  HTTPRoutes attach to HTTPS listeners same as HTTP ones and never
  see certificates.
- `mode: Passthrough`: gateway does NOT decrypt, routes on SNI only,
  backend terminates TLS. Use TLSRoute, not HTTPRoute (no HTTP
  matching on an encrypted stream).
- Cert Secret in a DIFFERENT namespace than the Gateway? That
  cross-ns certificateRef needs a ReferenceGrant in the Secret's
  namespace (from Gateway, to Secret). Same rule as backends.

## HTTPRoute (namespaced)

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: checkout
  namespace: shop
spec:
  parentRefs:
  - name: main                 # Gateway; same ns unless namespace: set
    # sectionName: https       # optionally pin to ONE listener
  hostnames:
  - "shop.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix       # PathPrefix | Exact
        value: /pay
      # headers / queryParams / method matches also exist
    backendRefs:
    - name: payments-api
      port: 80                 # required, unlike Ingress
      # namespace: payments    # cross-ns: needs ReferenceGrant
      # weight: 90             # traffic split across multiple refs
    # filters: requestHeaderModifier, requestRedirect, urlRewrite...
```

Attachment is a handshake, BOTH sides must agree:
route `parentRefs` names the Gateway AND the listener's
`allowedRoutes` permits the route's namespace AND hostnames overlap.
Any of the three failing = condition `Accepted: False`.

Siblings for other protocols: GRPCRoute (v1); TLSRoute, TCPRoute,
UDPRoute (experimental channel).

## ReferenceGrant: cross-namespace is deny by default

Any reference that crosses a namespace boundary (route -> Service,
gateway -> cert Secret) is refused unless the TARGET namespace
consents. The grant lives WHERE THE TARGET LIVES; the direction is
the part everyone inverts under pressure.

```yaml
apiVersion: gateway.networking.k8s.io/v1beta1    # note: v1beta1
kind: ReferenceGrant
metadata:
  name: allow-shop-routes
  namespace: payments          # the TARGET's namespace
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: shop
  to:
  - group: ""                  # core group for Service, empty string
    kind: Service
    # name: payments-api       # optional, narrows to one object
```

It grants the REFERENCE, not traffic. Two consequences, both tested:

- NetworkPolicies still apply separately on the data path.
- No grant does NOT block direct pod-to-Service traffic. Curling
  `payments-api.payments.svc` from any pod works regardless;
  namespaces are not network boundaries. Only traffic THROUGH the
  gateway proves the route and grant work.

## Installing a controller (playground setup)

The exam cluster has an implementation preinstalled; you only create
Gateways/HTTPRoutes there. On a kubeadm/KillerCoda playground nothing
is installed, and without a controller every object is inert. Two
layers to install, in order:

1. The Gateway API CRDs (the resource types themselves; they ship
   separately from Kubernetes):

```bash
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
```

2. An implementation. NGINX Gateway Fabric is the lightest for a
   playground (one deployment, ships its own GatewayClass `nginx`):

```bash
V=v1.6.2
kubectl apply -f https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/$V/deploy/crds.yaml
kubectl apply -f https://raw.githubusercontent.com/nginx/nginx-gateway-fabric/$V/deploy/nodeport/deploy.yaml
kubectl rollout status -n nginx-gateway deploy/nginx-gateway --timeout=180s
kubectl get gatewayclass          # nginx, Accepted: True
```

Two NodePort gotchas on a playground (both bit the retake drill):

```bash
# pin a predictable port and answer on EVERY node, not just the one
# running the NGF pod (manifest default is externalTrafficPolicy: Local)
kubectl patch svc nginx-gateway -n nginx-gateway --type=json -p '[
  {"op":"add","path":"/spec/ports/0/nodePort","value":30080},
  {"op":"replace","path":"/spec/externalTrafficPolicy","value":"Cluster"}]'
```

## Using it end to end

```bash
# 1. Gateway of class nginx (see skeleton above); controller provisions
#    the data plane and fills status
kubectl get gateway -n shop            # wait for PROGRAMMED True
# 2. HTTPRoute attached to it (see skeleton above)
kubectl describe httproute checkout -n shop   # Accepted + ResolvedRefs True?
# 3. traffic through the NodePort with the Host header
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H 'Host: shop.example.com' http://localhost:30080/pay
```

Expected behavior while building up: 404 = listener answers but no
route matches that host/path; 500 = route attached but backends
unresolved (check ResolvedRefs, often a missing ReferenceGrant);
200 = whole chain works. On a cloud cluster skip the NodePort
patches, use the default LoadBalancer manifest and curl
`status.addresses` directly on port 80.

## Debugging: the conditions to read

`kubectl describe` each level, top down:

- GatewayClass: `Accepted` False/missing = no controller claims that
  controllerName.
- Gateway: `Accepted`, `Programmed` (data plane up?), per-listener
  `attachedRoutes` count, `status.addresses` (the IP to hit).
- HTTPRoute under `status.parents[]`:
  - `Accepted: False` = attachment handshake failed (allowedRoutes,
    hostname mismatch, wrong parentRef).
  - `ResolvedRefs: False, reason: RefNotPermitted` = missing or
    wrong ReferenceGrant.
  - `ResolvedRefs: False, reason: BackendNotFound` = wrong Service
    name/namespace.
  - Refs broken but route attached = gateway answers 500 for those
    paths; unmatched host/path = 404.

## Testing with curl: hostnames are match rules, not DNS

Nothing registers `shop.example.com` anywhere; DNS resolution happens
on the client BEFORE Kubernetes is involved. "Could not resolve
host" means your machine, not the cluster. Get packets to the
gateway's address and present the right Host header:

```bash
GW=$(kubectl get gateway main -n shop -o jsonpath='{.status.addresses[0].value}')
curl -sS -H 'Host: shop.example.com' http://$GW/pay
# or fake DNS for the session / the box:
curl --resolve shop.example.com:80:$GW http://shop.example.com/pay
echo "$GW shop.example.com" >> /etc/hosts
```

Use `-sS` or `-o /dev/null -w '%{http_code}\n'`; plain `-s` eats the
error message and a failed curl looks like an empty success. And
https only works if the listener is HTTPS with a cert; an HTTP:80
listener answers http only.

## Trap list

- Only GatewayClass is cluster-scoped.
- Fake/wrong `controllerName` = everything inert, no errors anywhere.
- `backendRefs` defaults to the ROUTE's namespace; crossing needs an
  explicit `namespace:` AND a ReferenceGrant in the target ns.
- ReferenceGrant is `v1beta1` while the rest is `v1`; `to.group: ""`
  for Service.
- TLS config and certs: Gateway listener's job, never the route's.
- `allowedRoutes` gates route->gateway; ReferenceGrant gates
  route->backend. Different knobs, both deny-ish by default
  (Same-namespace / same-namespace).
- backendRef `port` is required.
- Grant != traffic: NetworkPolicy is a separate layer; direct
  Service access bypasses the gateway entirely.

Practice: `practice/retake-drills/11-referencegrant-cross-ns/` runs
this end to end with a real controller (observe RefNotPermitted +
500, add the grant, watch it flip to 200).
