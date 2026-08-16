# Static pods

When it shows up: "create a static pod on node X", "which of these
pods is static", or any control plane troubleshooting (the apiserver,
scheduler, controller-manager, and etcd ARE static pods; see
[../01-troubleshooting/01-component-locations.md](../01-troubleshooting/01-component-locations.md)).

## What they are

Pods managed directly by the KUBELET from manifest files on the
node's disk, no apiserver, no scheduler involved. The apiserver only
shows a read-only "mirror pod" so kubectl can see them.

## Where the manifest folder is (do not assume)

Usually `/etc/kubernetes/manifests`, but exam questions love changing
it. Find it on the node:

```sh
ps aux | grep kubelet            # note the --config file path
grep staticPodPath /var/lib/kubelet/config.yaml
```

## Creating one (the exam steps)

The file must be on the TARGET node's disk, so the terminal matters:

```sh
ssh <node-name>                                    # 1. get onto the node
k run <pod-name> --image=<image> $do > /etc/kubernetes/manifests/<pod-name>.yaml
exit                                               # 3. back to the student node
k get po                                           # mirror pod appears, suffixed
```

(If kubectl is not usable on the node, write the YAML anywhere,
verify, and move it into the manifests folder.) The kubelet watches
the folder; saving the file IS the deploy.

## Identifying and deleting

- Name gives it away: mirror pods are suffixed with the node name,
  `<pod-name>-<node-name>` (like `etcd-controlplane`).
- Proof in YAML: `ownerReferences` shows `kind: Node`, not
  ReplicaSet/Job.
- `kubectl delete` on a static pod is futile; the kubelet recreates
  it because the file still exists. The ONLY delete is removing the
  manifest file from the node's staticPodPath.

## Static pods vs DaemonSets

Both run without you creating pods via the apiserver, but: static
pods belong to one node's kubelet and need the file per node;
DaemonSets ([04-daemonsets.md](04-daemonsets.md)) are a cluster-level
controller that covers all nodes with one object. "Deploy on every
node" = DaemonSet; "create a pod on node X that survives without the
control plane" = static pod.
