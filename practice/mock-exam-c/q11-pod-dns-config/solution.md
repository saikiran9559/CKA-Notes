# Q11 walkthrough: a Pod with hand-built DNS

`solution.sh` runs the fix end to end; this file explains each step
and WHY dnsPolicy None hands you the whole resolv.conf.

## The mental model first

The kubelet writes every pod's `/etc/resolv.conf` at creation time,
and `dnsPolicy` decides from what:

1. `ClusterFirst` (the default): cluster DNS IP plus the standard
   search domains.
2. `Default`: inherit the NODE's resolv.conf, no cluster DNS.
3. `None`: inject NOTHING; whatever you put in `spec.dnsConfig`
   becomes the ENTIRE file.

With None you own everything, which cuts both ways: full control for
a picky vendor container, but forget the search domains and every
short name (`svc`, `svc.namespace`) stops resolving. So this task is
really "rebuild ClusterFirst by hand": the kube-dns Service IP as
nameserver, the three standard searches, and an ndots option.

## Step 1: find the cluster DNS Service IP

```bash
DNSIP=$(kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}')
echo "cluster DNS Service IP: $DNSIP"
```

Expected: usually `10.96.0.10`. CoreDNS runs the pods, but the
Service is still named `kube-dns` for compatibility, and the
SERVICE's ClusterIP is what belongs in resolv.conf. Never use a
CoreDNS pod IP: pods are replaced and their IPs change; the Service
IP is stable.

## Step 2: create the Pod with dnsPolicy None and a full dnsConfig

```bash
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: resolver
  namespace: project-dns
spec:
  dnsPolicy: "None"
  dnsConfig:
    nameservers:
    - ${DNSIP}
    searches:
    - project-dns.svc.cluster.local
    - svc.cluster.local
    - cluster.local
    options:
    - name: ndots
      value: "2"            # string, not integer
  containers:
  - name: resolver
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
EOF
kubectl -n project-dns wait --for=condition=Ready pod/resolver --timeout=120s
```

Reasoning per dictated field:

- `dnsPolicy: "None"`: tells the kubelet to inject nothing; without
  this, dnsConfig entries would be MERGED into the default file
  instead of replacing it.
- `nameservers: [$DNSIP]`: the kube-dns Service IP from step 1; this
  keeps cluster-internal names resolvable.
- the three `searches`: own namespace first
  (`project-dns.svc.cluster.local`), then `svc.cluster.local`, then
  `cluster.local`. This is exactly what ClusterFirst would have
  written, and it is what makes short names like
  `kubernetes.default` work.
- `options: [{name: ndots, value: "2"}]`: the value MUST be a quoted
  string; an unquoted 2 is an integer and the apiserver rejects the
  spec. ndots 2 means names with fewer than 2 dots try the search
  domains first.
- Note the heredoc is unquoted (`<<EOF`, not `<<'EOF'`) so the shell
  expands `${DNSIP}` into the manifest.

## Step 3: capture the pod's actual resolv.conf

```bash
kubectl -n project-dns exec resolver -- cat /etc/resolv.conf \
  | tee /opt/course/11/resolv.conf
```

Expected:

```
nameserver 10.96.0.10
search project-dns.svc.cluster.local svc.cluster.local cluster.local
options ndots:2
```

This is the proof that dnsConfig became the literal file content:
nothing else was injected. `tee` shows it and writes the required
answer file in one go.

## Step 4: prove lookups work

```bash
kubectl -n project-dns exec resolver -- nslookup kubernetes.default.svc.cluster.local
```

Expected: the FQDN resolves to the kubernetes Service IP (usually
10.96.0.1) via server 10.96.0.10. Using the full FQDN keeps the test
independent of the search list; if the FQDN resolves but a short
name does not, the problem is the searches, not the nameserver.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: spec fields as dictated, resolv.conf file content,
working lookup.

## What to remember for the exam

- dnsPolicy map: ClusterFirst = default cluster DNS, Default = the
  NODE's resolv.conf, None = only what dnsConfig says. The names
  are misleading; "Default" is NOT the default.
- With None you must rebuild the searches yourself or short names
  break; copy the three standard domains with your namespace first.
- The nameserver is the kube-dns SERVICE ClusterIP from kube-system,
  never a CoreDNS pod IP.
- dnsConfig option values are strings: `value: "2"`, quoted.
- Test with the full FQDN first to separate nameserver problems from
  search-domain problems.
