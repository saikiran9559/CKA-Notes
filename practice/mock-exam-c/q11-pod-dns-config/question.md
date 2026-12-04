# Q11: A Pod with hand-built DNS

**Domain:** Services & Networking | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [DNS for Services and Pods (Pod DNS config)](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/#pod-dns-config)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

A vendor container misbehaves with the default resolv.conf, so the
team wants full control of Pod DNS.

Create Pod `resolver` (image `busybox:1.36`, command `sleep 1d`) in
Namespace `project-dns`:

1. `dnsPolicy: None` so Kubernetes injects NOTHING
2. A `dnsConfig` that rebuilds what is needed by hand:
   - nameserver: the cluster DNS Service IP (find it in
     kube-system)
   - searches: `project-dns.svc.cluster.local`, `svc.cluster.local`,
     `cluster.local`
   - option `ndots` with value `2`
3. Write the Pod's actual `/etc/resolv.conf` into
   `/opt/course/11/resolv.conf`
4. Prove lookups work from the Pod:
   `nslookup kubernetes.default.svc.cluster.local` must resolve

## Acceptance criteria

- [ ] dnsPolicy None plus the dictated dnsConfig in the Pod spec
- [ ] resolv.conf file shows the cluster DNS IP, the 3 searches, ndots:2
- [ ] FQDN lookup works from inside the Pod

## Hints

<details><summary>Hint 1: find the DNS Service IP</summary>
`k -n kube-system get svc kube-dns` (CoreDNS sits behind the
Service still named kube-dns, usually 10.96.0.10). That IP, not a
Pod IP, goes into dnsConfig.nameservers.
</details>

<details><summary>Hint 2: the spec fields</summary>
Docs search "dns config": `spec.dnsPolicy: "None"` and
`spec.dnsConfig` with `nameservers`, `searches`, and
`options: [{name: ndots, value: "2"}]`. Note the value is a STRING.
With dnsPolicy None, whatever you write here IS the whole
resolv.conf.
</details>
