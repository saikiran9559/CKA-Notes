# Scenario 02: Resolve SERVICE.NAMESPACE.custom-domain

**Domain:** coredns | **Difficulty:** Hard | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Legacy applications in this cluster address services as
`<service>.<namespace>.custom-domain` instead of the standard
`<service>.<namespace>.svc.cluster.local`. Make the legacy names
work cluster-wide:

1. Back up the current coredns ConfigMap to
   `/root/coredns-backup.yaml` first.
2. Reconfigure CoreDNS so that any name ending in `.custom-domain`
   resolves exactly like the same name ending in
   `.svc.cluster.local` (the `rewrite` plugin).
3. Restart CoreDNS gracefully.
4. Prove it from the pod `resolver` in namespace `dnstest`:
   `web.dnstest.custom-domain` must return the SAME IP as
   `web.dnstest.svc.cluster.local` (Service `web` exists there),
   and normal names must still work.

## Acceptance criteria

- [ ] backup exists and is pristine (no rewrite in it)
- [ ] Corefile rewrites .custom-domain to .svc.cluster.local
- [ ] web.dnstest.custom-domain resolves to web's ClusterIP
- [ ] kubernetes.default still resolves (nothing broken)

## Hints

<details><summary>Hint 1: the plugin</summary>
CoreDNS's `rewrite` plugin rewrites the QUERY name before the
kubernetes plugin answers it. One line inside the `.:53 {` block.
</details>

<details><summary>Hint 2: the exact line</summary>

```
rewrite name suffix .custom-domain .svc.cluster.local
```

`suffix` mode swaps the ending, which is precisely the
SERVICE.NAMESPACE mapping wanted here. Place it near the top of
the block (next to errors/ready); then rollout restart coredns.
</details>

<details><summary>Hint 3: testing</summary>
`k exec resolver -n dnstest -- nslookup web.dnstest.custom-domain`
should show the same Address as
`k get svc web -n dnstest -o jsonpath='{.spec.clusterIP}'`.
</details>
