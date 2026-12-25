# Scenario 01 walkthrough: Identify and document this cluster's CNI

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A CNI leaves fingerprints in exactly three places, and you check
them in this order: `/etc/cni/net.d/` holds the CONFIG (the file
names the plugin; when several files exist, the lowest-numbered one
wins), `/opt/cni/bin/` holds the BINARIES, and `kube-system` holds
the agent DaemonSet. Separately, kubeadm hands every node a slice of
the pod network, stored on the node object as `.spec.podCIDR`. All
four answers in this task come from reading those locations, not
from memory.

## Step 1: name the plugin from the config directory

```bash
ls /etc/cni/net.d/
echo "cilium" > /root/cni-name.txt
```

Expected: `05-cilium.conflist`. The filename alone names the plugin,
faster than any kubectl command. Cross-check with
`kubectl get ds -n kube-system`: a `cilium` DaemonSet confirms it
(ignore `cilium-envoy`, that is Cilium's proxy sidecar, not the CNI).

## Step 2: record the config file's full path and peek inside

```bash
CONF=$(ls /etc/cni/net.d/*cilium* | head -1)
echo "$CONF" > /root/cni-conf.txt
cat "$CONF" | head -5
```

Expected: the file content shows `"name": "cilium"` and
`"type": "cilium-cni"`. The `type` field is what containerd uses to
pick the binary from /opt/cni/bin, which is why this file existing
is what makes pod networking possible at all (scenario 02 breaks
exactly this).

## Step 3: read the node's podCIDR from the node object

```bash
kubectl get node "$(hostname)" -o jsonpath='{.spec.podCIDR}' > /root/pod-cidr.txt
```

Expected: a range like `10.244.0.0/24`. It lives in `.spec`, not
`.status`: it is an assignment made to the node (by kubeadm's
controller manager), not something the node reports. Each node gets
its own slice of the cluster pod network.

## Step 4: count ready agents from the DaemonSet status

```bash
kubectl get ds cilium -n kube-system -o jsonpath='{.status.numberReady}' > /root/agents.txt
```

Expected: the READY count, e.g. `1` on a single-node playground.
Reading `.status.numberReady` via jsonpath puts the exact number in
the file with no column-parsing mistakes; it is the same value the
READY column of `kubectl get ds` shows.

## Step 5: prove it

```bash
for f in cni-name cni-conf pod-cidr agents; do echo "--- $f.txt"; cat /root/$f.txt; echo; done
bash lab.sh verify
```

Expected: all four files print sensible values and verify is all
green (it recomputes podCIDR and the ready count live, so stale
answers fail).

## What to remember for the exam

- The two CNI directories, cold: config in `/etc/cni/net.d/`
  (lowest number wins), binaries in `/opt/cni/bin/`.
- `ls /etc/cni/net.d/` identifies the CNI faster than anything else;
  `k get ds -n kube-system` is the cross-check.
- podCIDR is on the NODE object, under `.spec.podCIDR`, jsonpath it
  out rather than eyeballing describe output.
- DaemonSet readiness: `.status.numberReady` (or the READY column).
- Know the sidekicks: cilium-envoy is not the CNI; the agent
  DaemonSet is simply named `cilium`.
