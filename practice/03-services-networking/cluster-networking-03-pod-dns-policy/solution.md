# Scenario 03 walkthrough: One pod cannot resolve services; the rest can

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A pod's `dnsPolicy` decides what the kubelet writes into its
resolv.conf. `ClusterFirst` (the real default for pods) gets the
kube-dns ClusterIP plus the cluster search domains. `Default`
(confusingly named) means "inherit the NODE's resolv.conf": the
node's upstream resolver, no cluster domains at all. Such a pod
resolves google.com fine but is completely blind to every cluster
name. The field is immutable on a running pod, so the fix is always
get the spec, correct the policy, delete, recreate.

## Step 1: confirm the asymmetry

```bash
kubectl exec control -n dnspol -- nslookup db.dnspol.svc.cluster.local      # works
kubectl exec legacy-app -n dnspol -- nslookup db.dnspol.svc.cluster.local   # fails
```

Expected: control resolves, legacy-app times out or NXDOMAINs. One
pod broken while a sibling in the same namespace works clears
CoreDNS immediately: the difference must be in the POD.

## Step 2: compare the two resolv.confs

```bash
kubectl exec control -n dnspol -- cat /etc/resolv.conf
kubectl exec legacy-app -n dnspol -- cat /etc/resolv.conf
```

Expected: control shows `nameserver 10.96.0.10` plus
`search dnspol.svc.cluster.local svc.cluster.local cluster.local`.
legacy-app shows the NODE's resolver and no cluster search domains.
That exact signature (node resolver, no cluster domains, external
names fine) means `dnsPolicy: Default`. Confirm on the spec:

```bash
kubectl get pod legacy-app -n dnspol -o jsonpath='{.spec.dnsPolicy}'   # Default
```

## Step 3: recreate the pod with the right policy

dnsPolicy cannot be edited in place; delete and reapply, keeping the
required name, image, and command:

```bash
kubectl delete pod legacy-app -n dnspol --force --grace-period=0

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: legacy-app
  namespace: dnspol
spec:
  dnsPolicy: ClusterFirst      # or omit the line entirely; same result
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
EOF

kubectl wait --for=condition=Ready pod/legacy-app -n dnspol --timeout=120s
```

`ClusterFirst` is what a pod gets when you say nothing, so deleting
the line works too. No /etc/hosts entries, no dnsConfig nameserver
hacks: the task is to fix the POLICY, and anything else would leave
the wrong policy in place.

## Step 4: prove it

```bash
kubectl exec legacy-app -n dnspol -- nslookup db.dnspol.svc.cluster.local
bash lab.sh verify
```

Expected: the lookup now returns db's ClusterIP, and verify is all
green. Note the FULL FQDN in the test: busybox's nslookup does not
walk search domains, so a short-name failure proves nothing on this
image.

## What to remember for the exam

- `dnsPolicy: Default` = inherit the NODE's resolv.conf, cluster
  names dead. The actual default for pods is `ClusterFirst`. The
  naming is the trap.
- Signature of the fault: external DNS works, every cluster name
  fails, resolv.conf shows the node's resolver with no
  svc.cluster.local search domains.
- One pod broken, siblings fine = diff the pods (resolv.conf, then
  spec), not CoreDNS.
- dnsPolicy and dnsConfig are immutable on running pods: fix the
  YAML, delete, recreate.
- Test with full FQDNs when the image is busybox; its nslookup
  ignores search domains and fakes failures on healthy clusters.
