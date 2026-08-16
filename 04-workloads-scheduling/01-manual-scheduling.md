# Manual scheduling

When it shows up: the question says "schedule this pod on node X
without the scheduler", or pods hang in Pending and
`k get po -n kube-system` shows the scheduler missing/broken. No
scheduler means nobody sets `nodeName`, so pods stay Pending forever.

## Steps

1. New pod: set the node directly in the spec at creation:

```yaml
spec:
  nodeName: <node-name>   # under spec, same level as containers
  containers:
  - name: <container-name>
    image: <image>
```

Generate the skeleton first (`k run <pod-name> --image=<image> $do >
pod.yaml`), add the `nodeName` line, apply. The pod starts without
any scheduler involved.

2. Existing Pending pod: `nodeName` cannot be added to a running/
   pending pod via edit (the API rejects it; only the scheduler can
   bind it, through the Binding subresource). Fastest exam fix:

```sh
k get po <pod-name> -o yaml > pod.yaml
# add nodeName: <node-name> under spec
k replace --force -f pod.yaml
```

The textbook alternative is POSTing a Binding object to the pod's
binding API; know it exists, but recreate-with-nodeName is faster and
less error-prone under time pressure.

3. Verify: `k get po -o wide` shows the pod Running on the target
   node.

## Adjacent facts the same questions test

- `nodeName` bypasses EVERYTHING: taints, affinity, and resource
  checks are not evaluated. It can land a pod on a tainted control
  plane node.
- Do not confuse with `nodeSelector` (labels, still needs the
  scheduler) or affinity (rules, still needs the scheduler).
  `nodeName` is the only one that works with no scheduler at all.
- Static pods are the other no-scheduler mechanism, but they belong
  to the kubelet and a manifest file, not to a one-off question about
  placing a pod.
