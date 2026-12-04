# Scenario 02: Who makes Services work here, and prove it

**Domain:** cluster-networking | **Difficulty:** Medium-Hard | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `dpath` runs a 2-replica deployment behind Service
`web`. Investigate how THIS cluster implements Services and
document it:

1. `/root/proxy-impl.txt`: write `kube-proxy` if a kube-proxy
   DaemonSet serves this cluster, otherwise write `cilium`
   (Cilium's kube-proxy replacement). One word.
2. `/root/backends.txt`: the pod IPs that traffic to `web`'s
   ClusterIP gets forwarded to, one per line.
3. `/root/rules.txt`: the actual datapath evidence containing the
   Service's ClusterIP: the matching `iptables-save` lines
   (kube-proxy clusters) OR the matching `cilium service list`
   lines (Cilium clusters).

## Acceptance criteria

- [ ] proxy-impl.txt correct for this cluster
- [ ] backends.txt = exactly the service's endpoint IPs
- [ ] rules.txt non-empty and contains web's ClusterIP

## Hints

<details><summary>Hint 1: who proxies?</summary>
`k get ds -n kube-system`: a kube-proxy DaemonSet = iptables/ipvs
mode. No kube-proxy but a cilium DaemonSet = eBPF replacement
(`crictl ps` showing cilium-agent is the same tell).
</details>

<details><summary>Hint 2: the two evidence commands</summary>
kube-proxy: `iptables-save | grep <svc-name or ClusterIP>`.
Cilium: `k -n kube-system exec ds/cilium -- cilium service list | grep <ClusterIP>`.
Backends are also always visible runtime-independently:
`k get endpointslices -n dpath -l kubernetes.io/service-name=web -o yaml`.
</details>
