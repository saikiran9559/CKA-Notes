# Scenario 03: One pod cannot resolve services; the rest can

**Domain:** cluster-networking | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (fault confirmed). Start your timer!`

## Task

Namespace `dnspol` runs a service `db` and two client pods. Pod
`control` resolves `db` fine; pod `legacy-app` cannot resolve ANY
cluster name (external names work from it). Nothing is wrong with
CoreDNS.

Fix `legacy-app` so it resolves cluster services. Keep its name,
image (busybox:1.36), and sleep command.

## Acceptance criteria

- [ ] legacy-app resolves db.dnspol.svc.cluster.local (and
      kubernetes.default.svc.cluster.local). Test with FULL names:
      busybox's nslookup does not apply search domains, so short
      names failing proves nothing here.
- [ ] pod still named legacy-app, image busybox:1.36
- [ ] the fix addressed the pod's DNS POLICY (not /etc/hosts hacks)

## Hints

<details><summary>Hint 1: one pod broken = compare the pods</summary>
Cluster DNS fine + one pod blind = look at THAT pod's resolv.conf:
`k exec legacy-app -n dnspol -- cat /etc/resolv.conf` vs the same
in control. The broken one points at the NODE's resolver, not the
kube-dns ClusterIP, and has no search domains. That is the
signature of `dnsPolicy: Default`.
</details>

<details><summary>Hint 2: the fix path</summary>
`dnsPolicy: Default` means "inherit the NODE's resolv.conf"
(confusingly named; the actual default for pods is ClusterFirst).
dnsPolicy is immutable on a running pod: get its YAML, set
`dnsPolicy: ClusterFirst` (or delete the line), delete and
recreate.
</details>
