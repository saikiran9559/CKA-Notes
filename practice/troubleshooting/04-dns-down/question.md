# Scenario 04: Every DNS lookup in the cluster fails

**Domain:** Troubleshooting | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (DNS confirmed broken). Start your timer!`

## Task

Apps across the cluster report that every name lookup fails, both
cluster names and external ones. A test pod `resolver` exists in
namespace `dnsfix`.

Find out why and restore cluster DNS so that:

```bash
k exec resolver -n dnsfix -- nslookup kubernetes.default
```

succeeds.

Constraint: restore what is there; do NOT install anything new or
hand-craft replacement pods.

## Acceptance criteria

- [ ] CoreDNS serving again in kube-system (ready replicas >= 1)
- [ ] nslookup of `kubernetes.default` from `resolver` succeeds

## Hints

<details><summary>Hint 1: both internal AND external dead</summary>
That pattern means the DNS SERVER is unreachable, not a bad
upstream (bad upstream kills only external names). Check who
serves DNS: `k get deploy,svc -n kube-system | grep -i dns`.
</details>

<details><summary>Hint 2: look at the replica count</summary>
A deployment with 0/0 replicas has no pods and the kube-dns
Service has no endpoints. Nobody deleted anything; someone SCALED.
`k scale` it back (2 is the kubeadm default).
</details>
