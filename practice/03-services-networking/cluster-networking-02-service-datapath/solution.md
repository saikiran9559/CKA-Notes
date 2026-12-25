# Scenario 02 walkthrough: Who makes Services work here, and prove it

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A ClusterIP is a virtual address: no interface owns it, no pod
listens on it. SOMETHING on every node rewrites packets addressed to
it into packets addressed to a real pod IP. On most clusters that
something is kube-proxy writing iptables (or ipvs) rules; on Cilium
clusters with kube-proxy replacement it is eBPF maps, and there are
NO iptables service rules to find. So step zero of any datapath
question is identifying which implementation runs here, because that
decides which tool can show you the evidence. The list of backend
pod IPs, in contrast, is implementation-independent: it always lives
in EndpointSlices.

## Step 1: grab the ClusterIP you will be tracing

```bash
SVC_IP=$(kubectl get svc web -n dpath -o jsonpath='{.spec.clusterIP}')
```

Everything downstream greps for this IP, so capture it once.

## Step 2: identify the proxy implementation

```bash
kubectl get ds kube-proxy -n kube-system
```

Expected: either the kube-proxy DaemonSet exists (iptables/ipvs
mode) or you get `NotFound` and a `cilium` DaemonSet is there
instead (eBPF kube-proxy replacement). This single check picks the
branch:

```bash
# kube-proxy cluster:
echo "kube-proxy" > /root/proxy-impl.txt
# cilium cluster:
echo "cilium" > /root/proxy-impl.txt
```

## Step 3: pull the datapath evidence with the matching tool

On a kube-proxy cluster:

```bash
sudo iptables-save | grep -E "dpath/web|$SVC_IP" > /root/rules.txt
```

Expected: a KUBE-SERVICES line matching the ClusterIP, jumping to a
KUBE-SVC chain, which load-balances to KUBE-SEP chains that DNAT to
pod IPs. kube-proxy helpfully comments rules with `dpath/web`, which
is why the grep includes the namespace/name as well as the IP.

On a Cilium cluster:

```bash
kubectl -n kube-system exec ds/cilium -- cilium service list \
  | grep "$SVC_IP" > /root/rules.txt
```

Expected: one line showing the frontend `<ClusterIP>:80` mapping to
the backend pod IPs, read straight from the BPF maps. Running
iptables-save here would find nothing service-related, which is why
step 2 had to come first.

## Step 4: list the backends the runtime-independent way

```bash
kubectl get endpointslices -n dpath -l kubernetes.io/service-name=web \
  -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' \
  | sed '/^$/d' > /root/backends.txt
```

Expected: exactly 2 pod IPs, one per line. EndpointSlices are the
API-level truth about where Service traffic goes; both kube-proxy
and Cilium program their datapaths FROM this object, so it works
identically on either cluster. The label selector
`kubernetes.io/service-name=web` is how you find the slices owned by
a specific Service.

## Step 5: prove it

```bash
cat /root/proxy-impl.txt /root/backends.txt /root/rules.txt
bash lab.sh verify
```

Expected: verify computes the truth live on this cluster and passes
all three files: impl word correct, backends equal to the endpoint
IPs, rules.txt non-empty and containing web's ClusterIP.

## What to remember for the exam

- Step zero of any Service datapath question:
  `k get ds -n kube-system`. kube-proxy present = iptables/ipvs; only
  cilium = eBPF replacement, and iptables will show you nothing.
- Evidence commands by implementation: `iptables-save | grep <ip>`
  vs `k -n kube-system exec ds/cilium -- cilium service list`.
- Backends are ALWAYS in EndpointSlices, found via the label
  `kubernetes.io/service-name=<svc>`; never depend on the datapath
  tool for the backend list.
- kube-proxy comments its rules with `<namespace>/<service>`, so
  grepping the name works as well as grepping the IP.
- A ClusterIP never answers ping and nothing listens on it; absence
  of a process on that IP is normal, not a fault.
