# Cluster upgrade with kubeadm

When it shows up: "upgrade the control plane / worker node to
v<version>". The heaviest-weighted task type on the exam. In the
exam, search "upgrade kubeadm" in the docs and copy from
`/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/`; the
sequences below match that page (v1.34 edition) verbatim, with 1.34
standing in for whatever version the question names.

## Rules first

- One MINOR version at a time: 1.33 -> 1.34 -> 1.35, no skipping.
- Order: FIRST control plane node, then other control plane nodes,
  then workers one by one.
- Skew: kubelet may lag the apiserver by up to 3 minor versions;
  kubectl within 1.
- `k get no` VERSION column shows each node's KUBELET version; it
  changes only after step 4 on that node, not after `upgrade apply`
  (classic "did my upgrade work" confusion).
- If allowed, snapshot etcd first
  ([02-etcd-backup-restore.md](02-etcd-backup-restore.md)).

## Which terminal runs what

Two places, keep them straight:

- ON THE NODE being upgraded (`ssh <node-name>` from the student
  terminal first): everything that touches packages or services,
  steps 0, 1, 2, and 4. This applies to control plane nodes too, ssh
  into them just like workers.
- FROM THE STUDENT TERMINAL (where kubectl talks to the cluster):
  steps 3 and 5 (drain/uncordon) and the final verify. `exit` the ssh
  session before running them.

The rhythm per node: drain (student) -> ssh in -> upgrade (node) ->
exit -> uncordon (student).

## Step 0 (on the node): point apt at the new minor's repo (the step people miss)

The package repo is PER MINOR version; without this, apt cannot see
the new packages at all:

```sh
nano /etc/apt/sources.list.d/kubernetes.list
```

Change only the version in the URL, so the line reads:

```
deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.34/deb/ /
```

If the file (or the signing key) does NOT exist yet, set the repo up
from scratch (from the pkgs.k8s.io announcement, which lives under
kubernetes.io/blog, allowed in the exam; v1.34 substituted for the
target minor in BOTH commands):

```sh
sudo mkdir -p /etc/apt/keyrings   # only on older Debian/Ubuntu
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.34/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.34/deb/ /" | sudo tee /etc/apt/sources.list.d/kubernetes.list
```

Either way, then list what is available and note the exact patch
version:

```sh
sudo apt-get update
sudo apt-cache madison kubeadm
```

## Step 1 (on the node): upgrade kubeadm (first control plane node)

```sh
sudo apt-mark unhold kubeadm && \
sudo apt-get update && sudo apt-get install -y kubeadm='1.34.x-*' && \
sudo apt-mark hold kubeadm
```

(Replace `1.34.x-*` with the real patch, e.g. `1.34.1-1.1`, from
apt-cache madison. The unhold/hold wrapper exists because the
packages are version-pinned on kubeadm clusters.)

## Step 2 (on the node): plan and apply (first control plane node only)

```sh
kubeadm version                      # confirm kubeadm is new
sudo kubeadm upgrade plan            # shows what it will do
sudo kubeadm upgrade apply v1.34.x   # upgrades control plane components
```

This upgrades the apiserver/controller-manager/scheduler/etcd static
pods. Node still shows the OLD version in `k get no`, that is
expected.

## Step 3 (from the student terminal): drain the node

```sh
kubectl drain <node-name> --ignore-daemonsets
```

(Run from wherever kubectl works; add the other drain flags only if
it refuses, see [04-node-maintenance.md](04-node-maintenance.md).)

## Step 4 (on the node): upgrade kubelet and kubectl

```sh
sudo apt-mark unhold kubelet kubectl && \
sudo apt-get update && sudo apt-get install -y kubelet='1.34.x-*' kubectl='1.34.x-*' && \
sudo apt-mark hold kubelet kubectl

sudo systemctl daemon-reload
sudo systemctl restart kubelet
```

## Step 5 (from the student terminal): uncordon

```sh
kubectl uncordon <node-name>
```

## Other control plane nodes and workers

Repeat steps 0-5 on each node with ONE substitution in step 2:

```sh
sudo kubeadm upgrade node    # instead of "upgrade apply"; no plan needed
```

That single command difference (apply vs node) is the trap. The
terminal rhythm is the same as above: drain from the student
terminal, ssh in for the package/kubeadm/kubelet steps, exit,
uncordon.

## Verify

```sh
kubectl get nodes    # every node shows v1.34.x once ITS kubelet is done
```
