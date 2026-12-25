# Q13 walkthrough: extension interfaces: CNI, CSI, CRI facts

`solution.sh` runs the fix end to end; this file explains where each
fact lives and why that is the authoritative place to read it.

## The mental model first

Kubernetes stays pluggable through three interfaces, and each one
leaves evidence in a different layer. CNI (networking) is pure
node-level config: the kubelet/runtime reads the first file in
`/etc/cni/net.d/` to wire pod networking; the file name usually
names the plugin. CRI (container runtime) is the kubelet's gRPC
socket, set as `containerRuntimeEndpoint` in
`/var/lib/kubelet/config.yaml`, and the runtime reports its version
up into `node.status.nodeInfo`. CSI (storage) is the only one of the
three that registers real API objects: `kubectl get csidrivers`
lists every installed driver. Knowing WHICH layer to query (file on
the node, kubelet config, or apiserver) is the whole question.

## Step 1: identify the CNI plugin and its config file

```bash
ls /etc/cni/net.d/
CONF_FILE="/etc/cni/net.d/$(ls /etc/cni/net.d/ | head -1)"
case "$CONF_FILE" in
  *cilium*) CNI=cilium ;;
  *calico*) CNI=calico ;;
  *flannel*) CNI=flannel ;;
  *weave*) CNI=weave ;;
  *) CNI=$(basename "$CONF_FILE") ;;
esac
```

Expected: one config file such as `05-cilium.conflist`; files sort
alphabetically and the runtime takes the first one, hence `head -1`.
The name itself reveals the plugin (the case statement just maps the
known ones). Cross-check if unsure: the CNI agent runs as a
DaemonSet in kube-system (`kubectl -n kube-system get ds`).

## Step 2: read the CRI socket from the kubelet config

```bash
SOCK=$(grep containerRuntimeEndpoint /var/lib/kubelet/config.yaml | awk '{print $2}' | tr -d '"')
echo "$SOCK"
```

Expected: something like `unix:///run/containerd/containerd.sock`.
The kubelet config file is the source of truth for which socket the
kubelet dials; `crictl info` would show the same thing because
crictl speaks CRI directly against that socket.

## Step 3: read the runtime version from the node object

```bash
CRIV=$(kubectl get node controlplane -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}')
echo "$CRIV"
```

Expected: e.g. `containerd://1.7.x`. This comes from the apiserver:
the kubelet asks the runtime over CRI and publishes the answer in
`nodeInfo`, so it is both the runtime name and version in one field,
exactly what the answer file wants.

## Step 4: count the CSIDriver objects

```bash
CSIN=$(kubectl get csidrivers --no-headers 2>/dev/null | wc -l | tr -d ' ')
echo "$CSIN"
```

Expected: a small number, possibly `0` on a bare kubeadm cluster.
Unlike CNI and CRI, CSI drivers register themselves as cluster-scoped
API objects, so the apiserver is the right place to count them.
`--no-headers` makes `wc -l` count only real rows; `tr -d ' '`
strips wc's padding so the file gets a clean number.

## Step 5: write the answer file in the exact dictated format

```bash
cat > /opt/course/13/extensions.txt <<EOF
cni-plugin: ${CNI}
cni-config: ${CONF_FILE}
cri-socket: ${SOCK}
cri-version: ${CRIV}
csi-drivers: ${CSIN}
EOF
cat /opt/course/13/extensions.txt
```

Expected: five `key: value` lines matching the task's template, for
example:

```
cni-plugin: cilium
cni-config: /etc/cni/net.d/05-cilium.conflist
cri-socket: unix:///run/containerd/containerd.sock
cri-version: containerd://1.7.27
csi-drivers: 0
```

The grader checks facts for THIS cluster, so every value was read
from the live system, never typed from memory.

## Step 6: run the grader

```bash
bash lab.sh verify
```

Expected: all five lines accepted.

## What to remember for the exam

- Three interfaces, three evidence layers: CNI = files in
  `/etc/cni/net.d/` (first file wins), CRI = kubelet's
  `containerRuntimeEndpoint` in `/var/lib/kubelet/config.yaml`,
  CSI = `kubectl get csidrivers` API objects.
- `node.status.nodeInfo.containerRuntimeVersion` gives runtime name
  and version in one jsonpath; no SSH needed for that part.
- `crictl info` and `crictl version` talk CRI directly, no apiserver
  required: useful when the control plane itself is down.
- The CNI config FILE NAME usually names the plugin; confirm with
  the kube-system DaemonSets.
- For "write facts to a file" tasks, read every value from the live
  cluster with commands; memory-typed answers fail the grader.
