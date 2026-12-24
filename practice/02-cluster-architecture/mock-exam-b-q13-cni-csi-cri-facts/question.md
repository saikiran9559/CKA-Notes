# Q13: Extension interfaces: CNI, CSI, CRI facts

**Domain:** Cluster Architecture | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Container Runtime Interface (CRI)](https://kubernetes.io/docs/concepts/architecture/cri/) | [Network Plugins](https://kubernetes.io/docs/concepts/extend-kubernetes/compute-storage-net/network-plugins/) | [Storage (CSI volumes)](https://kubernetes.io/docs/concepts/storage/volumes/#csi)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Document how this cluster implements the three extension
interfaces. Write your answers into `/opt/course/13/extensions.txt`
EXACTLY in this format (one `key: value` per line):

```
cni-plugin: <name of the installed CNI plugin>
cni-config: <full path of its config file in the CNI config dir>
cri-socket: <containerRuntimeEndpoint of the kubelet on controlplane>
cri-version: <containerRuntimeVersion reported by node controlplane>
csi-drivers: <number of CSIDriver objects in the cluster>
```

## Acceptance criteria

- [ ] All five lines present and factually correct for THIS cluster

## Hints

<details><summary>Hint 1: where each fact lives</summary>
CNI: `ls /etc/cni/net.d/` (the config file names the plugin, e.g.
`05-cilium.conflist`); confirm with the DaemonSets/Pods in
kube-system. CRI: `k get node controlplane -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}'`
and the kubelet flag/config:
`ps aux | grep kubelet | grep -o 'container-runtime-endpoint[^ ]*'`
or `/var/lib/kubelet/config.yaml` (containerRuntimeEndpoint). CSI:
`k get csidrivers` (CSINode/CSIDriver API objects exist even when
the list is small).
</details>

<details><summary>Hint 2: crictl knows too</summary>
`crictl info` prints the runtime config incl. the socket;
`crictl version` the runtime version. These tools talk CRI
directly, no apiserver needed.
</details>
