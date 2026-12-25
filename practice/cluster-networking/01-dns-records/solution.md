# Scenario 01 walkthrough: DNS record shapes, into answer files

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Every Service gets a DNS name with a fixed shape:
`<svc>.<ns>.svc.<cluster-domain>`, and the default cluster domain is
`cluster.local`. A normal ClusterIP Service resolves to its ONE
virtual IP; a headless Service (clusterIP: None) resolves to ONE A
RECORD PER READY POD, because there is no virtual IP to hide behind.
The DNS server every pod talks to is itself a Service, `kube-dns` in
`kube-system`, and its ClusterIP is what every pod's resolv.conf
points at. You never have to memorize answers: the cluster will
print all three if you ask it the right way.

## Step 1: let nslookup spell out the FQDN for you

```bash
kubectl exec resolver -n dnsrec -- nslookup api
echo "api.dnsrec.svc.cluster.local" > /root/fqdn.txt
```

Expected: the lookup succeeds and prints
`Name: api.dnsrec.svc.cluster.local` with one Address. The trick:
nslookup of the SHORT name shows the canonical FQDN it expanded to
via the search domains, so the cluster confirms the 5-part shape
(svc name, namespace, `svc`, then the two-part cluster domain). Write
exactly that into the answer file.

## Step 2: count the headless A records

```bash
kubectl exec resolver -n dnsrec -- nslookup api-headless \
  | awk '/^Name:/{f=1} f && /^Address/{c++} END{print c}' > /root/headless-count.txt
cat /root/headless-count.txt
```

Expected: `2`, because the deployment has 2 ready replicas and a
headless lookup returns one A record per ready pod.

Why the awk filter: nslookup's output STARTS with an Address line
for the DNS SERVER it queried. Counting every `Address` line would
give 3. The `/^Name:/{f=1}` gate only counts Address lines AFTER the
`Name:` line, which are the actual answer records. Miscounting this
is the classic trap in this task.

## Step 3: read the DNS Service's own ClusterIP

```bash
kubectl get svc kube-dns -n kube-system -o jsonpath='{.spec.clusterIP}' > /root/dns-ip.txt
kubectl exec resolver -n dnsrec -- cat /etc/resolv.conf | head -2
```

Expected: something like `10.96.0.10` in the file, and the
resolv.conf print shows `nameserver 10.96.0.10`, the same value.
The cross-check matters: the kube-dns Service IP, any pod's
resolv.conf nameserver, and the kubelet's `clusterDNS` setting are
three views of the SAME address. If they ever disagree, that
disagreement is itself the fault (see the node-wrong-DNS drill).

## Step 4: prove it

```bash
bash lab.sh verify
```

Expected: all checks green: fqdn.txt has the exact 5-part FQDN,
headless-count.txt matches the number of ready endpoints, dns-ip.txt
matches the kube-dns ClusterIP.

## What to remember for the exam

- Service record shape: `<svc>.<ns>.svc.cluster.local`. Pods get
  `<ip-with-dashes>.<ns>.pod.cluster.local`, rarely asked but the
  `svc` vs `pod` label is the difference.
- Never guess an FQDN: `nslookup <short-name>` from any pod prints
  the canonical name it resolved. Free answer.
- Headless Service = clusterIP: None = one A record per READY pod.
  Normal Service = exactly one A record (the ClusterIP).
- nslookup's first Address line is the DNS server, not an answer
  record. Count only the lines after `Name:`.
- The cluster DNS IP lives in three places that must agree: svc
  kube-dns, pod resolv.conf, kubelet clusterDNS.
