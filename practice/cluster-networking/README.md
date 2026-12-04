# Cluster networking & DNS practice scenarios

Drills for the DNS record shapes, pod DNS policies, and the
service datapath (kube-proxy iptables OR Cilium eBPF; scenario 02
adapts to whichever the playground runs). Complements
practice/coredns (Corefile ops) and practice/troubleshooting
(dns-down, service chain).

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | dns-records | FQDN shapes, headless vs ClusterIP, kube-dns | 10 min |
| 02 | service-datapath | who proxies Services here + reading its table | 10 min |
| 03 | pod-dns-policy | dnsPolicy Default vs ClusterFirst, one broken pod | 10 min |
| 04 | short-names | dnsConfig searches: resolve bare "db" across ns | 10 min |

Tooling caveat baked into these drills: busybox's nslookup does NOT
apply resolv.conf search domains (short names NXDOMAIN on healthy
clusters). Scripts therefore test with full FQDNs, and scenarios
01/04 use the jessie-dnsutils image, whose nslookup behaves
properly. Remember the same caveat when debugging DNS by hand.
