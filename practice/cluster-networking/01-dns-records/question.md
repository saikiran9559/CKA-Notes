# Scenario 01: DNS record shapes, into answer files

**Domain:** cluster-networking | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `dnsrec` has a 2-replica deployment behind TWO services:
`api` (normal ClusterIP) and `api-headless` (headless). A pod
`resolver` is there for testing. Produce three answer files:

1. `/root/fqdn.txt`: the FULL DNS name (including the cluster
   domain) of the service `api`, one line.
2. `/root/headless-count.txt`: the NUMBER of A records a lookup of
   `api-headless` returns from inside the cluster (just the
   number).
3. `/root/dns-ip.txt`: the ClusterIP of the cluster's DNS Service
   itself (the address every pod's resolv.conf points at).

## Acceptance criteria

- [ ] fqdn.txt: the exact 5-part service FQDN
- [ ] headless-count.txt: matches the number of ready endpoints
- [ ] dns-ip.txt: matches the kube-dns Service's ClusterIP

## Hints

<details><summary>Hint 1: the record shape</summary>
Services: `<svc>.<ns>.svc.<cluster-domain>`; the default cluster
domain is cluster.local. Confirm from inside:
`k exec resolver -n dnsrec -- nslookup api` prints the canonical
name it resolved.
</details>

<details><summary>Hint 2: headless and the DNS IP</summary>
Headless = no ClusterIP, the lookup returns ONE A RECORD PER READY
POD (count the Address lines). The DNS service:
`k get svc -n kube-system kube-dns` or read
`k exec resolver -n dnsrec -- cat /etc/resolv.conf`.
</details>
