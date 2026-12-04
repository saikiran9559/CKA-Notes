# Q15: CoreDNS custom domain

**Domain:** Services & Networking | **Weight:** 6% | **Time:** ~12 min
**Quick Reference:** [Customizing DNS Service](https://kubernetes.io/docs/tasks/administer-cluster/dns-custom-nameservers/) | [CoreDNS rewrite plugin](https://coredns.io/plugins/rewrite/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (cluster DNS confirmed working). Start your timer!`

## Task

The CoreDNS configuration in the cluster needs to be updated:

1. Make a backup of the existing CoreDNS configuration and store it
   at `/opt/course/15/coredns_backup.yaml`. You should be able to
   fast-recover from that backup.
2. Update the CoreDNS configuration in the cluster so that
   `SERVICE.NAMESPACE.svc.custom-domain` resolves to the SAME
   address as `SERVICE.NAMESPACE.svc.cluster.local` (in ADDITION to
   it, cluster.local must keep working).

Test your configuration, for example from a Pod with `busybox:1.36`;
this should return an IP address:
`nslookup kubernetes.default.svc.custom-domain`

## Acceptance criteria

- [ ] `/opt/course/15/coredns_backup.yaml` holds the CoreDNS ConfigMap YAML
- [ ] `kubernetes.default.svc.custom-domain` resolves in-cluster
- [ ] `kubernetes.default.svc.cluster.local` STILL resolves

## Hints

<details><summary>Hint 1: where the config lives</summary>
ConfigMap `coredns` in kube-system holds the Corefile. Back it up
with `k -n kube-system get cm coredns -o yaml > ...`. After editing,
CoreDNS pods must reload:
`k -n kube-system rollout restart deploy coredns`.
</details>

<details><summary>Hint 2: the mechanism</summary>
The `rewrite` plugin, placed BEFORE the kubernetes plugin block:
`rewrite name suffix .custom-domain .cluster.local` rewrites matching
queries so the kubernetes plugin answers them like cluster.local
ones. Grep for "rewrite" on the CoreDNS docs if allowed, or recall
the plugin name; the Corefile syntax is one line.
</details>
