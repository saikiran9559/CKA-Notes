# Drill 2-2: DNS dead on ONE node, CoreDNS is innocent

**Domain:** Troubleshooting | **Difficulty:** Hard | **Time:** ~15 min
**Quick Reference:** [Debugging DNS Resolution](https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/) | [Kubelet configuration](https://kubernetes.io/docs/tasks/administer-cluster/kubelet-config-file/)
**Playground:** tile "Kubernetes" (2-node kubeadm) REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Pod `dns-check` in Namespace `nodedns` (runs on `node01`) cannot
resolve ANY cluster name. CoreDNS is healthy, pods on the
controlplane resolve fine, and the kube-dns Service has endpoints.
The problem is node-local.

1. Diagnose where the pod's resolver actually points and compare it
   with where it SHOULD point.
2. Fix the root cause on `node01` so that NEW pods on that node get
   working DNS. Persist the fix in the kubelet's config file, then
   restart the kubelet.
3. Recreate pod `dns-check` (same name, Namespace `nodedns`, pinned
   to `node01`, image
   `registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3`, command
   `sleep 3600`); it must resolve
   `kubernetes.default.svc.cluster.local`.
4. Constraints:
   - do NOT touch CoreDNS (Deployment, Service, or Corefile)
   - do NOT touch the controlplane's kubelet
   - no `dnsConfig`/`dnsPolicy` overrides on the pod; the NODE must
     be fixed

## Acceptance criteria

- [ ] node01 kubelet config's `clusterDNS` points at the kube-dns Service ClusterIP
- [ ] kubelet active on node01
- [ ] pod `dns-check` on node01, no dnsConfig override, resolv.conf has the right nameserver
- [ ] the pod resolves kubernetes.default.svc.cluster.local

## Hints

<details><summary>Hint 1: follow the resolv.conf</summary>
`kubectl exec -n nodedns dns-check -- cat /etc/resolv.conf` shows
which nameserver the pod got. Compare with
`kubectl -n kube-system get svc kube-dns`. A mismatch means the
KUBELET handed out the wrong IP: pods inherit `clusterDNS` from
`/var/lib/kubelet/config.yaml` on their node at POD CREATION time.
</details>

<details><summary>Hint 2: fix, restart, RECREATE</summary>
`ssh node01`, edit `clusterDNS:` in /var/lib/kubelet/config.yaml,
`systemctl restart kubelet`. The trap: the existing pod KEEPS its
old resolv.conf (it is written once, at sandbox creation). Delete
and recreate dns-check; only then does the new clusterDNS apply.
Also remember: always test with the FULL FQDN; this image's
nslookup handles search domains, busybox's does not.
</details>
