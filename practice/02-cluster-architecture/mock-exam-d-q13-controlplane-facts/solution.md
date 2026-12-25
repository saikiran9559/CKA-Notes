# Q13 walkthrough: document the control plane configuration

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Cluster facts live in three places, and knowing which to ask is the
whole task. Static pod manifests under `/etc/kubernetes/manifests/`
hold the FLAGS the control plane components actually run with; they
are authoritative and readable even when the API server is down.
Node objects hold per-node runtime facts such as the assigned
podCIDR. The `kubeadm-config` ConfigMap in kube-system records what
kubeadm was TOLD at init time (clusterName, serviceSubnet) and is
read again during upgrades. Five questions, three sources; map each
question to its source and the task becomes five one-liners.

## Step 1: service CIDR from the apiserver manifest

```bash
SVC=$(grep -o 'service-cluster-ip-range=[^ "]*' /etc/kubernetes/manifests/kube-apiserver.yaml | cut -d= -f2)
```

Expected: something like `10.96.0.0/12`. The apiserver flag is the
authority for the service CIDR; `grep -o` grabs exactly the
`flag=value` token and `cut` keeps the value.

## Step 2: node01's podCIDR from the Node object

```bash
POD=$(kubectl get node node01 -o jsonpath='{.spec.podCIDR}')
```

Expected: something like `10.244.1.0/24`. This is a PER-NODE fact
the controller-manager assigned at registration; no manifest on the
controlplane knows node01's slice, only the Node object does.

## Step 3: etcd facts from the etcd manifest

```bash
DATA=$(grep -o 'data-dir=[^ "]*' /etc/kubernetes/manifests/etcd.yaml | cut -d= -f2)
CCA=$(grep -o 'client-cert-auth=[^ "]*' /etc/kubernetes/manifests/etcd.yaml | head -1 | cut -d= -f2)
```

Expected: `DATA=/var/lib/etcd` and `CCA=true` on a default kubeadm
cluster. The `head -1` on client-cert-auth matters because the
manifest also contains `peer-client-cert-auth`, and the grep pattern
matches both; the plain flag comes first.

## Step 4: clusterName from the kubeadm-config ConfigMap

```bash
NAME=$(kubectl -n kube-system get cm kubeadm-config -o jsonpath='{.data.ClusterConfiguration}' \
  | grep '^clusterName:' | awk '{print $2}')
```

Expected: `kubernetes` unless the cluster was inited with a custom
name. The ConfigMap's `ClusterConfiguration` key is a YAML document
stored as a string, so jsonpath extracts the blob and grep/awk pick
the line out of it.

## Step 5: write the answer file in the dictated format

```bash
cat > /opt/course/13/cluster-facts.txt <<EOF
service-cidr: ${SVC}
node01-pod-cidr: ${POD}
etcd-data-dir: ${DATA}
etcd-client-cert-auth: ${CCA}
cluster-name: ${NAME}
EOF

cat /opt/course/13/cluster-facts.txt
```

Expected: five `key: value` lines, keys spelled exactly as the task
dictates. Fact-gathering questions are graded on format as much as
on content; echo the file back and compare against the task before
moving on.

## Step 6: prove it

```bash
bash lab.sh verify
```

All five lines present and factually correct for this cluster.

## What to remember for the exam

- Three sources, by heart: manifests in
  `/etc/kubernetes/manifests/` for component flags, Node objects for
  per-node facts (podCIDR), the kubeadm-config ConfigMap for init
  settings (clusterName, serviceSubnet).
- `grep -o 'flag=[^ "]*' <manifest> | cut -d= -f2` is the fastest
  way to lift one flag value out of a static pod manifest.
- Watch for near-duplicate flags: `client-cert-auth` also matches
  `peer-client-cert-auth`; anchor or `head -1` accordingly.
- podCIDR is per node and lives on the Node spec; the cluster-wide
  pod CIDR (controller-manager's `--cluster-cidr`) is a different
  fact; read which one the task asks for.
- kubeadm-config stores ClusterConfiguration as a string value;
  jsonpath to the key first, then grep inside it.
