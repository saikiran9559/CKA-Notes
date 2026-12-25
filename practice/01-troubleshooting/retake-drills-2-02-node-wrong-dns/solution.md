# Drill 2-2 walkthrough: DNS dead on one node

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Every pod gets its `/etc/resolv.conf` written by the KUBELET of the
node it lands on, at POD CREATION time, from the `clusterDNS` list in
`/var/lib/kubelet/config.yaml`. Three consequences drive this drill:

1. CoreDNS can be perfectly healthy while pods on ONE node cannot
   resolve anything, because their resolv.conf points somewhere dead.
2. The fault is per-node: pods on other nodes are fine. "Works on
   controlplane, broken on node01" means node-local config, not a
   cluster service.
3. Fixing the kubelet does NOT heal existing pods. resolv.conf is
   written once per pod sandbox; only pods created AFTER the fix get
   the new value. Fix, restart kubelet, then RECREATE the pod.

## Step 1: confirm the symptom precisely

```bash
kubectl exec -n nodedns dns-check -- nslookup kubernetes.default.svc.cluster.local
```

Expected: timeouts, then `connection timed out; no servers could be
reached`. Always use the FULL FQDN when testing; short names add a
search-domain variable you do not want in a diagnosis.

## Step 2: clear CoreDNS of suspicion

```bash
kubectl -n kube-system get pods -l k8s-app=kube-dns -o wide   # Running, both ready
kubectl -n kube-system get svc kube-dns                       # note the ClusterIP, e.g. 10.96.0.10
kubectl -n kube-system get endpointslices -l kubernetes.io/service-name=kube-dns
```

CoreDNS runs, the Service has endpoints. If you also run a quick test
pod WITHOUT pinning it to node01 and it resolves fine, you have the
key fact: the problem follows the NODE, not the cluster.

## Step 3: look at what the broken pod was given

```bash
kubectl exec -n nodedns dns-check -- cat /etc/resolv.conf
```

Expected:

```
nameserver 10.96.0.99      <- not the kube-dns ClusterIP
search nodedns.svc.cluster.local svc.cluster.local cluster.local
```

The pod is asking a dead IP. Nobody answers at 10.96.0.99; every
query times out. Who told the pod to use that IP? The kubelet on its
node.

## Step 4: inspect the kubelet config on node01

```bash
ssh node01
grep -A2 clusterDNS /var/lib/kubelet/config.yaml
```

Expected:

```yaml
clusterDNS:
- 10.96.0.99
```

Root cause found: node01's kubelet hands every new pod a wrong DNS
server. (On a real exam, also glance at `systemctl status kubelet`
to be sure nobody "fixed" it with a flag override.)

## Step 5: fix and restart the kubelet

Still on node01 (replace 10.96.0.10 with the ClusterIP you noted in
step 2 if it differs):

```bash
sed -i 's/- 10.96.0.99/- 10.96.0.10/' /var/lib/kubelet/config.yaml
systemctl restart kubelet
systemctl is-active kubelet     # active
exit
```

## Step 6: the trap: recreate the pod

The existing `dns-check` still has the OLD resolv.conf and always
will; a kubelet restart changes nothing for running sandboxes.

```bash
kubectl delete pod dns-check -n nodedns
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: dns-check
  namespace: nodedns
spec:
  nodeName: node01
  containers:
  - name: main
    image: registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3
    command: ["sleep", "3600"]
EOF
kubectl wait --for=condition=Ready pod/dns-check -n nodedns --timeout=120s
```

No `dnsPolicy`/`dnsConfig` overrides: the task requires the NODE to
be fixed, and an override would mask a still-broken kubelet.

## Step 7: prove it

```bash
kubectl exec -n nodedns dns-check -- cat /etc/resolv.conf      # nameserver 10.96.0.10
kubectl exec -n nodedns dns-check -- nslookup kubernetes.default.svc.cluster.local
bash lab.sh verify                                             # 6/6 green
```

## What to remember for the exam

- Diagnosis order: pod resolv.conf -> kube-dns Service IP -> compare.
  A mismatch always means kubelet config on that pod's node.
- `clusterDNS` lives in `/var/lib/kubelet/config.yaml`; restart the
  kubelet after editing; only NEW pods pick it up.
- "DNS broken for some pods, fine for others" = group the broken
  pods by NODE before touching anything cluster-wide.
- Test lookups with the full FQDN; busybox nslookup does not walk
  search domains and produces false negatives on healthy clusters
  (this drill's image, jessie-dnsutils, handles both).
