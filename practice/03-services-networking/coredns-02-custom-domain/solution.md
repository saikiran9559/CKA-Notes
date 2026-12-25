# Scenario 02 walkthrough: Resolve SERVICE.NAMESPACE.custom-domain

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

CoreDNS plugins form a chain, and `rewrite` sits in front of the
`kubernetes` plugin: it edits the QUERY NAME before any lookup
happens. `rewrite name suffix .custom-domain .svc.cluster.local`
means "whenever a query ends in .custom-domain, swap that ending for
.svc.cluster.local and continue". So `web.dnstest.custom-domain`
becomes `web.dnstest.svc.cluster.local` internally and gets that
record's answer; names NOT ending in .custom-domain pass through
untouched, which is why standard resolution survives. As always with
CoreDNS: back up before editing, and restart after, because the
Corefile is only read at process start.

## Step 1: backup FIRST

```bash
kubectl get cm coredns -n kube-system -o yaml > /root/coredns-backup.yaml
```

Expected: a ConfigMap YAML with no `rewrite` in it. The verifier
checks the backup is pristine; a backup taken after the edit fails.

## Step 2: insert the rewrite line

Interactively: `kubectl edit cm coredns -n kube-system` and type the
line under `errors` inside the `.:53 {` block. Scripted:

```bash
kubectl get cm coredns -n kube-system -o yaml \
  | sed '/^    errors$/a\    rewrite name suffix .custom-domain .svc.cluster.local' \
  | kubectl apply -f -
```

Expected: `configmap/coredns configured`. Why `suffix` mode: the
task is a pure ending swap that must work for EVERY
service.namespace pair, and suffix rewriting does exactly that with
one line. Placement near the top of the block matters: the rewrite
must run before the kubernetes plugin answers.

## Step 3: restart CoreDNS to load it

```bash
kubectl rollout restart deploy/coredns -n kube-system
kubectl rollout status deploy/coredns -n kube-system --timeout=120s
```

Expected: pods roll and go Ready. The ConfigMap change alone does
nothing to running pods; CoreDNS reads the Corefile at start. If the
new pods crashloop, the inserted line has a syntax or indentation
problem: restore the backup and redo step 2.

## Step 4: prove both directions

```bash
kubectl exec resolver -n dnstest -- nslookup web.dnstest.custom-domain
kubectl get svc web -n dnstest -o jsonpath='{.spec.clusterIP}{"\n"}'
kubectl exec resolver -n dnstest -- nslookup kubernetes.default.svc.cluster.local >/dev/null && echo "standard names OK"
```

Expected: the custom-domain lookup returns an Address equal to the
ClusterIP that jsonpath prints, proving the rewrite maps to the real
Service. The second lookup proves you did not break normal names: a
rewrite that is too broad (wrong mode, wrong suffix) would damage
standard resolution, and the verifier checks for exactly that
regression.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: pristine backup, the exact rewrite line in the Corefile,
`web.dnstest.custom-domain` resolving to web's ClusterIP, and
`kubernetes.default.svc.cluster.local` still resolving.

## What to remember for the exam

- Custom domain aliasing is one Corefile line:
  `rewrite name suffix .<alias> .svc.cluster.local`, placed inside
  `.:53 { ... }` before the kubernetes plugin.
- rewrite edits the query NAME before lookup; suffix mode swaps only
  the ending, so all service.namespace pairs work with one rule.
- The CoreDNS routine is always backup, edit, rollout restart,
  prove. Skipping the restart is the most common silent failure.
- Prove changes in BOTH directions: new name works AND old names
  still work. Graders check regressions.
- Compare nslookup's Address against
  `k get svc ... -o jsonpath='{.spec.clusterIP}'` for a hard match,
  not just "something resolved".
