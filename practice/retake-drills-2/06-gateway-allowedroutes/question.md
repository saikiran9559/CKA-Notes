# Drill 2-6: The route the Gateway refuses to adopt

**Domain:** Services & Networking | **Difficulty:** Hard | **Time:** ~15 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [Cross-Namespace routing](https://gateway-api.sigs.k8s.io/guides/multiple-ns/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok), internet for the CRDs and controller images

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
Setup installs NGINX Gateway Fabric; the gateway answers on NodePort
**30080**:

```bash
curl -s -o /dev/null -w '%{http_code}\n' \
  -H 'Host: app.example.com' http://localhost:30080/
```

## Task

The platform team owns Gateway `shared` in Namespace `infra`. The
app team owns HTTPRoute `web` in Namespace `web-app` (service and
deployment live there too). Both exist and look correct, yet the
curl above returns **404** and the app team swears their route
is fine. They are right; this is drill 11's lesson MIRRORED: last
time the backend was in another namespace, this time the ROUTE is.

1. Diagnose why the route is not attached to the gateway (the
   route's status conditions name the exact reason).
2. Fix it with LEAST privilege:
   - on the Gateway listener, allow routes from namespaces selected
     by the label `gateway-access: granted` (use `Selector`, not
     `All`)
   - label Namespace `web-app` accordingly
3. The curl must then return 200.
4. Do NOT move the route, service, or gateway between namespaces,
   and do not touch the HTTPRoute at all; it was never the problem.

## Acceptance criteria

- [ ] listener allowedRoutes uses from: Selector with gateway-access: granted
- [ ] namespace web-app carries the label
- [ ] route web: Accepted=True in status
- [ ] curl through NodePort 30080 with Host app.example.com returns 200
- [ ] nothing moved namespaces; HTTPRoute untouched

## Hints

<details><summary>Hint 1: where the refusal is recorded</summary>
`kubectl describe httproute web -n web-app`: condition
`Accepted: False`, reason `NotAllowedByListeners`. The gateway's
listener defaults to `allowedRoutes.namespaces.from: Same`, so a
route in ANOTHER namespace is politely ignored. Note the division of
labor: route->gateway attachment is the LISTENER's allowedRoutes;
route->backend crossing (drill 11) is a ReferenceGrant. Two
different knobs for two different directions.
</details>

<details><summary>Hint 2: the listener edit</summary>
`kubectl edit gateway shared -n infra`:

```yaml
    allowedRoutes:
      namespaces:
        from: Selector
        selector:
          matchLabels:
            gateway-access: granted
```

then `kubectl label ns web-app gateway-access=granted`. The
controller re-evaluates within seconds; watch Accepted flip to True
and listener attachedRoutes go 0 -> 1 in
`kubectl describe gateway shared -n infra`.
</details>
