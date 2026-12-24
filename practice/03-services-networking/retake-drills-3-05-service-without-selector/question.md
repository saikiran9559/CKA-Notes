# Drill 3-5: A Service with no selector (and why it still works)

**Domain:** Services & Networking | **Difficulty:** Medium | **Time:** ~12 min
**Quick Reference:** [Services without selectors](https://kubernetes.io/docs/concepts/services-networking/service/#services-without-selectors) | [EndpointSlices](https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The shop team's code connects to `db.shop.svc.cluster.local`. The
actual database is managed by ANOTHER team in Namespace `legacy`
(pod `pg`, port 80 in this lab) and must not be moved, labeled, or
fronted by a second workload. ExternalName is banned by policy
(no CNAMEs). Wire it up by hand:

1. In Namespace `shop`, create Service `db`: type ClusterIP,
   port 80, and NO selector at all.
2. Create the EndpointSlice in `shop` that backs it:
   - name `db-1`, `addressType: IPv4`
   - label `kubernetes.io/service-name: db` (THE link to the
     Service; without it nothing happens)
   - one endpoint: the current IP of pod `pg` in `legacy`, with
     `conditions.ready: true`, port 80
3. Prove it: from pod `tester` in `shop` (setup created it),
   `wget -qO- -T 3 http://db.shop.svc.cluster.local` must return the
   database's page.

## Acceptance criteria

- [ ] Service db in shop: ClusterIP, port 80, no selector, not ExternalName
- [ ] EndpointSlice db-1: right label, addressType IPv4, the pg pod's IP, ready
- [ ] tester reaches the legacy pod through db.shop.svc.cluster.local

## Hints

<details><summary>Hint 1: why no Endpoints appear on their own</summary>
The endpoint controller only populates slices for Services WITH a
selector. No selector = Kubernetes stays hands-off and waits for you
to provide the backend list yourself. The docs page "Services
without selectors" contains the exact EndpointSlice YAML; the
`kubernetes.io/service-name` label is what binds slice to Service.
</details>

<details><summary>Hint 2: the moving parts</summary>
Pod IP: `kubectl get pod pg -n legacy -o wide`. After applying both
objects, check the wiring before curling:
`kubectl get endpointslices -n shop` should show db-1 with the IP.
If wget times out, the slice label or `conditions.ready: true` is
usually what is missing; kube-proxy ignores not-ready endpoints.
</details>
