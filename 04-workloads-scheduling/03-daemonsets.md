# DaemonSets

When it shows up: "run this agent on every node", "how many pods of X
are running and why that number", or a DaemonSet that skips the
control plane node. Real examples already on every cluster:
kube-proxy and the CNI pod (`k get ds -n kube-system`).

## What it does

One pod per node, automatically: new node joins, pod appears; node
drains/leaves, pod goes. No `replicas` field exists, the node count IS
the replica count. Since v1.12 the pods are placed by the default
scheduler using node affinity injected per pod, so taints/affinity
rules apply to DaemonSet pods like any other.

## Writing one (no imperative command)

Same trick as ReplicaSet: generate a Deployment, then convert:

```sh
k create deploy <ds-name> --image=<image> $do > ds.yaml
```

Change `kind: Deployment` to `kind: DaemonSet` and DELETE two lines
that DaemonSets do not have: `replicas:` and `strategy:` (a leftover
`strategy:` fails apply; DaemonSets call it `updateStrategy`).
`apiVersion: apps/v1` stays. Selector/template wiring stays.

## Control plane coverage (the exam angle)

A DaemonSet only lands on the control plane node if its pods TOLERATE
the control plane taint:

```yaml
      tolerations:
      - key: "node-role.kubernetes.io/control-plane"
        operator: "Exists"
        effect: "NoSchedule"
```

That is why kube-proxy runs there but a hand-made DaemonSet skips it.
Expected pod count questions: nodes minus untolerated-tainted nodes;
`k describe ds <ds-name>` shows Desired/Current per the math.

## Verify

```sh
k get ds -A                       # desired vs ready counts
k get po -l <key>=<value> -o wide # one per node, node column proves it
```
