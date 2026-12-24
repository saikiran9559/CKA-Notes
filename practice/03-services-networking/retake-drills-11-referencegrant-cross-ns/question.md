# Drill 11: HTTPRoute to a backend in ANOTHER namespace

**Domain:** Services & Networking | **Difficulty:** Hard | **Time:** ~15 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [Cross-Namespace routing](https://gateway-api.sigs.k8s.io/guides/multiple-ns/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok), internet for the CRDs and controller images

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

Setup installs a real Gateway controller (NGINX Gateway Fabric) and
exposes the gateway on NodePort **30080** of every node, so you can
test your routing with curl from the node:

```bash
curl -s -o /dev/null -w '%{http_code}\n' \
  -H 'Host: shop.example.com' http://localhost:30080/pay
```

## Task

Namespace `shop` owns the storefront routing; the payments backend
lives in its OWN Namespace `payments` (Service `payments-api`,
port 80). A Gateway `main` already exists in `shop` and accepts
routes from its own namespace.

1. Create HTTPRoute `checkout` in Namespace `shop`:
   - attached to Gateway `main`
   - hostname `shop.example.com`
   - path `/pay` (PathPrefix) to Service `payments-api` port 80
     IN THE `payments` NAMESPACE (the backendRef needs an explicit
     namespace field)
2. Test it with the curl above. It fails (500): cross-namespace
   backendRefs are DENIED by default. Confirm the reason with
   `kubectl describe httproute checkout -n shop` (look at the
   ResolvedRefs condition)
3. Create the object in `payments` that permits exactly this
   reference (HTTPRoutes from `shop` -> Services here), named
   `allow-shop-routes`
4. Re-run the curl; it must now return 200

NOTE: curling the Service directly
(`payments-api.payments.svc.cluster.local`) proves nothing here; that
path never touches the gateway. Only the NodePort curl with the Host
header exercises the route and the grant.

## Acceptance criteria

- [ ] checkout: parentRef main, hostname set, /pay -> payments-api port 80 with namespace: payments
- [ ] ReferenceGrant allow-shop-routes in payments: from HTTPRoute/shop, to Service
- [ ] Nothing in the payments namespace was moved or duplicated into shop
- [ ] ResolvedRefs=True on the route and the curl through NodePort 30080 returns 200

## Hints

<details><summary>Hint 1: the missing namespace field</summary>
A backendRef defaults to the ROUTE's own namespace; pointing across
requires `namespace: payments` on the backendRef. Without a grant,
the controller sets ResolvedRefs=False with reason RefNotPermitted
and the gateway answers 500; that is the exam's trap wording.
</details>

<details><summary>Hint 2: ReferenceGrant shape</summary>
Lives in the TARGET namespace (payments), API group
`gateway.networking.k8s.io/v1beta1`:
`spec.from: [{group: gateway.networking.k8s.io, kind: HTTPRoute,
namespace: shop}]` and `spec.to: [{group: "", kind: Service}]`.
It grants the reference, not traffic: NetworkPolicies still apply
separately.
</details>
