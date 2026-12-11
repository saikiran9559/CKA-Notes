# Drill 11: HTTPRoute to a backend in ANOTHER namespace

**Domain:** Services & Networking | **Difficulty:** Hard | **Time:** ~12 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [Cross-Namespace routing](https://gateway-api.sigs.k8s.io/guides/multiple-ns/)
**Playground:** kubeadm (1 or 2 node), internet for the CRDs

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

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
2. Cross-namespace backendRefs are DENIED by default. Create the
   object in `payments` that permits exactly this reference
   (HTTPRoutes from `shop` -> Services here), named
   `allow-shop-routes`
3. No Gateway controller runs here; you are graded on the spec of
   both objects

## Acceptance criteria

- [ ] checkout: parentRef main, hostname set, /pay -> payments-api port 80 with namespace: payments
- [ ] ReferenceGrant allow-shop-routes in payments: from HTTPRoute/shop, to Service
- [ ] Nothing in the payments namespace was moved or duplicated into shop

## Hints

<details><summary>Hint 1: the missing namespace field</summary>
A backendRef defaults to the ROUTE's own namespace; pointing across
requires `namespace: payments` on the backendRef. Without a grant, a
real controller would set ResolvedRefs=False with reason
RefNotPermitted; that is the exam's trap wording.
</details>

<details><summary>Hint 2: ReferenceGrant shape</summary>
Lives in the TARGET namespace (payments), API group
`gateway.networking.k8s.io/v1beta1`:
`spec.from: [{group: gateway.networking.k8s.io, kind: HTTPRoute,
namespace: shop}]` and `spec.to: [{group: "", kind: Service}]`.
It grants the reference, not traffic: NetworkPolicies still apply
separately.
</details>
