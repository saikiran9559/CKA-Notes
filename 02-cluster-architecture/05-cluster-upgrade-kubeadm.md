# Cluster upgrade with kubeadm

When it shows up: "upgrade the control plane / worker node to
v<version>". The heaviest-weighted task type on the exam. Do NOT
memorize the commands: search "upgrade kubeadm" in the docs
(/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/) and copy
each step; this note is the map plus the traps.

## Rules first

- One MINOR version at a time: 1.33 -> 1.34 -> 1.35, no skipping.
- Order: ALL control plane nodes first, then workers one by one.
- Skew: kubelet may lag the apiserver by up to 3 minor versions;
  kubectl within 1. `k get no` VERSION column shows the KUBELET
  version, so it does not change after upgrading the control plane
  components, only after upgrading that node's kubelet (classic
  "did my upgrade work" confusion).

## Control plane node

```sh
# 0. the step people miss: the apt repo is PER MINOR; point it at the target
vim /etc/apt/sources.list.d/kubernetes.list   # v1.<target-minor> in the URL
apt update

# 1. upgrade kubeadm itself, then plan and apply
apt-get install -y kubeadm=<full-version>
kubeadm upgrade plan
kubeadm upgrade apply v<full-version>

# 2. then the node components, like any node
k drain <node-name> --ignore-daemonsets
apt-get install -y kubelet=<full-version> kubectl=<full-version>
systemctl daemon-reload && systemctl restart kubelet
k uncordon <node-name>
```

## Worker node

Same shape, ONE command differs:

```sh
kubeadm upgrade node        # NOT "upgrade apply"; that is the trap
```

(drain the worker from the control plane node, upgrade
kubeadm/kubelet/kubectl on the worker via apt, restart kubelet,
uncordon.)

## Verify

```sh
k get no          # every node shows the target version once ITS kubelet is upgraded
kubeadm version
```

Take an etcd snapshot before starting when the question allows it
([02-etcd-backup-restore.md](02-etcd-backup-restore.md)); upgrades
are the scenario backups exist for.
