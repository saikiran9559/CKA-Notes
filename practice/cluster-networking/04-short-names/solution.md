# Scenario 04 walkthrough: Make the bare name "db" resolve across namespaces

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Short names only work because of resolv.conf SEARCH domains. A pod
in namespace `tools` gets the generated list
`tools.svc.cluster.local svc.cluster.local cluster.local`, so the
bare name `db` is tried as `db.tools.svc.cluster.local` and then
`db.svc.cluster.local`, never as anything in `prod`. That is why
`db.prod` works (it matches via `svc.cluster.local`) while `db`
fails. The per-pod knob is `dnsConfig.searches`, which APPENDS
domains to the generated list under the default ClusterFirst policy.
Appending `prod.svc.cluster.local` makes `db` expand to
`db.prod.svc.cluster.local`, touching nothing cluster-wide. Like
dnsPolicy, dnsConfig is immutable on a running pod: recreate.

## Step 1: confirm the exact failure shape

```bash
kubectl exec client -n tools -- nslookup db         # fails
kubectl exec client -n tools -- nslookup db.prod    # works
```

Expected: bare `db` NXDOMAINs, `db.prod` resolves. "Partial name
fails, longer name works" is the fingerprint of a search-domain
problem, not a DNS-server problem. CoreDNS is answering fine; the
pod just never ASKS for the right FQDN.

## Step 2: read the search list to see why

```bash
kubectl exec client -n tools -- cat /etc/resolv.conf
```

Expected:

```
search tools.svc.cluster.local svc.cluster.local cluster.local
```

No domain in that list turns `db` into a name that exists. The fix
is to add one that does: `prod.svc.cluster.local`.

## Step 3: recreate the pod with dnsConfig.searches

dnsConfig is immutable, so delete and reapply with the same name,
image, and command the task requires:

```bash
kubectl delete pod client -n tools --force --grace-period=0

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: client
  namespace: tools
spec:
  dnsConfig:
    searches:
    - prod.svc.cluster.local
  containers:
  - name: client
    image: registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3
    command: ["sleep", "3600"]
EOF

kubectl wait --for=condition=Ready pod/client -n tools --timeout=120s
```

Why this and nothing else: the task forbids CoreDNS edits, extra
Services, and hostAliases. `dnsConfig.searches` is the only per-pod
mechanism that changes short-name expansion, and it works WITH the
default ClusterFirst policy (no dnsPolicy change needed). The image
matters too: jessie-dnsutils' nslookup honors search domains;
busybox's does not, so it could never prove the fix.

## Step 4: prove it

```bash
kubectl exec client -n tools -- cat /etc/resolv.conf   # search list now ends with prod.svc.cluster.local
kubectl exec client -n tools -- nslookup db            # resolves to prod's db ClusterIP
bash lab.sh verify
```

Expected: the search line gained `prod.svc.cluster.local` appended
after the three generated domains, the bare lookup returns the db
Service's ClusterIP, and verify is all green.

## What to remember for the exam

- "Short name fails, FQDN works" = search-domain problem. Read the
  pod's resolv.conf before suspecting CoreDNS.
- Default pod search list: `<own-ns>.svc.cluster.local`,
  `svc.cluster.local`, `cluster.local`. Cross-namespace bare names
  are never in it.
- `dnsConfig.searches` APPENDS to the generated list under
  ClusterFirst; it does not replace it, so same-namespace names keep
  working.
- dnsConfig and dnsPolicy are immutable on running pods: fix YAML,
  delete, recreate.
- Pick a test image whose nslookup walks search domains
  (jessie-dnsutils yes, busybox no), or you cannot trust the test.
