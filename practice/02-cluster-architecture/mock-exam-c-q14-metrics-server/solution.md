# Q14 walkthrough: install metrics-server and read the numbers

`solution.sh` runs the fix end to end; this file explains each step
and WHY the TLS flag is the make-or-break detail.

## The mental model first

`kubectl top` does not talk to kubelets. The chain is: each kubelet
exposes resource stats -> metrics-server scrapes ALL kubelets ->
metrics-server registers the APIService `v1beta1.metrics.k8s.io` on
the apiserver -> `kubectl top` and the HPA query that API. If any
link is missing, `kubectl top` errors with "Metrics API not
available". The classic kubeadm/playground quirk: kubelet serving
certificates are self-signed, so metrics-server refuses to scrape
them and never turns Ready. The giveaway log line is
"x509: cannot validate certificate", and the lab-grade fix is the
`--kubelet-insecure-tls` argument (production would instead give
kubelets proper serving certs). Expect a 30-60s delay after the pod
is Ready before the first numbers appear.

## Step 1: install from the official release manifest

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

Expected: a batch of created objects: ServiceAccount, RBAC, Service,
the metrics-server Deployment in kube-system, and the APIService
`v1beta1.metrics.k8s.io`. On this cluster the pod will start but
stay NOT Ready; checking
`kubectl -n kube-system logs deploy/metrics-server` shows the x509
error against the kubelets, which tells you the next step.

## Step 2: add --kubelet-insecure-tls to the Deployment

```bash
kubectl -n kube-system patch deploy metrics-server --type json -p '[
  {"op": "add",
   "path": "/spec/template/spec/containers/0/args/-",
   "value": "--kubelet-insecure-tls"}
]'
kubectl -n kube-system rollout status deploy/metrics-server --timeout=180s
```

Expected: `deployment.apps/metrics-server patched`, then a clean
rollout. The JSON patch `add` with path ending in `/args/-` APPENDS
to the existing args array without retyping the other flags; the
same edit by hand would be
`kubectl -n kube-system edit deploy metrics-server` and adding the
line under `containers[0].args`. The flag makes metrics-server
accept the kubelets' self-signed serving certs, so the scrape
succeeds and the readiness probe starts passing.

## Step 3: wait for the Metrics API to answer

```bash
echo "waiting for the APIService and the first scrape (~60s)..."
for i in $(seq 1 40); do
  kubectl top node >/dev/null 2>&1 && break
  sleep 5
done
```

A Ready pod is not enough: the APIService must flip to Available and
the FIRST scrape cycle must complete before `kubectl top` returns
data. Polling `kubectl top node` itself is the honest readiness
check, because it exercises the full chain. You can watch the
APIService directly with
`kubectl get apiservice v1beta1.metrics.k8s.io`.

## Step 4: record the node metrics

```bash
kubectl top node | tee /opt/course/14/top-nodes.txt
```

Expected: a table with CPU(cores), CPU%, MEMORY(bytes), MEMORY% per
node. `tee` both displays it and writes the required answer file.

## Step 5: the two hungriest kube-system pods by memory

```bash
kubectl top pod -n kube-system --sort-by=memory --no-headers \
  | head -2 | awk '{print $1}' > /opt/course/14/top-pods.txt
cat /opt/course/14/top-pods.txt
```

Expected: two pod names, one per line (often etcd and the
apiserver). `--sort-by=memory` sorts descending, `--no-headers`
removes the header row so `head -2` takes exactly the top two data
lines, and `awk '{print $1}'` keeps only the NAME column as the task
demands.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: Deployment running with the flag, APIService
Available, both answer files filled with real output.

## What to remember for the exam

- The metrics chain: kubelet -> metrics-server -> APIService
  v1beta1.metrics.k8s.io -> kubectl top / HPA. "Metrics API not
  available" means a link in that chain, not a kubectl problem.
- metrics-server not Ready on kubeadm clusters is almost always the
  kubelet TLS issue; the log line is "x509: cannot validate
  certificate" and the lab fix is `--kubelet-insecure-tls`.
- JSON patch with path `/spec/template/spec/containers/0/args/-`
  appends one arg without disturbing the rest.
- After the pod is Ready, metrics still need ~30-60s; poll
  `kubectl top node` instead of trusting pod status.
- `kubectl top pod --sort-by=memory --no-headers | head -N` is the
  reliable "top N consumers" recipe; sort is descending.
