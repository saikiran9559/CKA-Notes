# Scenario 04: Make the bare name "db" resolve across namespaces

**Domain:** cluster-networking | **Difficulty:** Hard | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (fault confirmed). Start your timer!`

## Task

A legacy binary inside pod `client` (namespace `tools`) is
hardcoded to connect to the bare hostname `db`. The database
Service `db` lives in namespace `prod`. Right now, `db` does not
resolve from `client` (the full name `db.prod` does).

Make the bare name `db` resolve correctly from `client`, by
adjusting the POD's DNS configuration (do not touch CoreDNS, do
not create extra Services, no hostAliases).

Keep the pod's name, image
(registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3, chosen
because its nslookup honors search domains; busybox's does not),
and command.

## Acceptance criteria

- [ ] `nslookup db` from client resolves to the prod db Service's
      ClusterIP
- [ ] pod spec carries the dnsConfig that makes it work
- [ ] CoreDNS ConfigMap untouched, no new Services, no hostAliases

## Hints

<details><summary>Hint 1: why "db" fails but "db.prod" works</summary>
resolv.conf search domains expand short names. The pod's default
list is `tools.svc.cluster.local svc.cluster.local cluster.local`:
"db" is tried in TOOLS, never in prod. "db.prod" matches via
`svc.cluster.local`. So the fix is adding prod's search domain to
THIS pod.
</details>

<details><summary>Hint 2: the field</summary>
Pod spec `dnsConfig.searches` appends to the generated search list
(works with the default ClusterFirst policy):

```yaml
  dnsConfig:
    searches:
    - prod.svc.cluster.local
```

dnsConfig is immutable on a running pod: recreate. Docs: search
"dns config" (the Pod DNS task page has this exact block).
</details>
