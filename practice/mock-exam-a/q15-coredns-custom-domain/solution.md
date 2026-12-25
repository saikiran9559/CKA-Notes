# Q15 walkthrough: CoreDNS custom domain via rewrite

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Cluster DNS behaviour is just the Corefile inside the `coredns`
ConfigMap in kube-system. The `kubernetes` plugin only answers for
`cluster.local`, so a fake suffix like `custom-domain` returns
NXDOMAIN unless something translates it first. That something is the
`rewrite` plugin: `rewrite name suffix .custom-domain .cluster.local`
turns the query into one the kubernetes plugin already knows how to
answer. Two traps: the rewrite line must sit BEFORE the kubernetes
block in the server stanza (plugins run in order), and a ConfigMap
edit does not reach running CoreDNS pods instantly, so you restart
the deployment.

## Step 1: back up the ConfigMap

```bash
kubectl -n kube-system get cm coredns -o yaml > /opt/course/15/coredns_backup.yaml
```

Expected: a YAML file whose `data.Corefile` shows the current server
stanza (`.:53 { ... kubernetes cluster.local ... }`). This single
file is a full fast-recovery path: `kubectl apply -f` it and restart
CoreDNS. Reading it also shows you exactly where to insert the
rewrite line.

## Step 2: insert the rewrite line and apply

In the exam you would do this interactively:
`kubectl -n kube-system edit cm coredns`. The script does the same
edit non-interactively:

```bash
kubectl -n kube-system get cm coredns -o yaml \
  | sed 's/^\(\s*\)ready$/\1ready\n\1rewrite name suffix .custom-domain .cluster.local/' \
  | kubectl apply -f -
```

Expected: `configmap/coredns configured`. The line lands right after
`ready`, which is before the `kubernetes` plugin block; any spot
before it works, after it does not, because by then the kubernetes
plugin has already answered (or failed) the original name. The
resulting Corefile contains:

```
ready
rewrite name suffix .custom-domain .cluster.local
kubernetes cluster.local in-addr.arpa ip6.arpa { ... }
```

Note cluster.local keeps working untouched: rewrite only matches
names ending in `.custom-domain` and leaves everything else alone.

## Step 3: restart CoreDNS so pods read the new Corefile

```bash
kubectl -n kube-system rollout restart deploy coredns
kubectl -n kube-system rollout status deploy coredns --timeout=120s
```

Expected: `deployment "coredns" successfully rolled out`. Mounted
ConfigMaps sync eventually and CoreDNS can reload, but "eventually"
is minutes; a rollout restart makes the change live now, which is
what you want with a ticking exam clock.

## Step 4: test BOTH domains

```bash
kubectl run q15-test --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup kubernetes.default.svc.custom-domain
kubectl run q15-test2 --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup kubernetes.default.svc.cluster.local
```

Expected: both return the same IP (the kubernetes Service ClusterIP,
typically 10.96.0.1). Testing only the new domain is half a proof;
the task explicitly says cluster.local must KEEP working, and a
botched Corefile (bad syntax, wrong placement) can break it. Use
full FQDNs so search domains do not blur the result.

## Step 5: prove it

```bash
bash lab.sh verify
```

The verifier checks the backup file holds the coredns ConfigMap YAML
and that both FQDNs resolve from a test pod.

## What to remember for the exam

- Cluster DNS config = ConfigMap `coredns` in kube-system; back it
  up with `get cm -o yaml >` before touching it.
- `rewrite name suffix .OLD .NEW` must appear BEFORE the
  `kubernetes` plugin block; Corefile plugins execute in order.
- After editing the ConfigMap, always
  `rollout restart deploy coredns` and wait for rollout status;
  do not sit hoping for the auto-reload.
- Verify both the new behaviour AND that the old behaviour
  survived; DNS edits are easy to half-break.
- Fast recovery from a bad edit: `kubectl apply -f` the backup,
  restart CoreDNS again.
