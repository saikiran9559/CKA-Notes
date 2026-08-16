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

The textbook alternative, and what the scheduler itself actually
does, is POSTing a Binding object to the pod's binding subresource.
No delete needed; the pod binds in place:

```yaml
apiVersion: v1
kind: Binding
metadata:
  name: <pod-name>
target:
  apiVersion: v1
  kind: Node
  name: <node-name>
```

Sent as JSON to the API (easiest via `kubectl proxy` in a second
terminal, which handles auth):

```sh
kubectl proxy &
curl -X POST http://localhost:8001/api/v1/namespaces/<namespace>/pods/<pod-name>/binding \
  -H "Content-Type: application/json" \
  -d '{"apiVersion":"v1","kind":"Binding","metadata":{"name":"<pod-name>"},"target":{"apiVersion":"v1","kind":"Node","name":"<node-name>"}}'
```

Under time pressure, recreate-with-nodeName is still the faster and
less error-prone route; reach for the Binding POST when the question
forbids deleting the pod.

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
