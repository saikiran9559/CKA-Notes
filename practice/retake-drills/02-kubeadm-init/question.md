# Drill 2: Bootstrap the cluster with kubeadm init

**Domain:** Cluster Architecture, Installation & Configuration | **Difficulty:** Hard | **Time:** ~15 min
**Quick Reference:** [Creating a cluster with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/) | [Installing Addons (CNI)](https://kubernetes.io/docs/concepts/cluster-administration/addons/)
**Playground:** same "Ubuntu 24.04" VM as Drill 1 (Drill 1 must be completed first)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (packages present, no cluster). Start your timer!`

## Task

Turn this prepared machine into a working single-node cluster:

1. Initialize the controlplane with kubeadm using pod network CIDR
   `10.244.0.0/16`. Write the exact init command you ran into
   `/opt/course/r2/init-command.sh` BEFORE running it.
2. Configure kubectl access for root the official way
   (admin.conf copied to `~/.kube/config`)
3. Install the flannel CNI from its release manifest:
   `https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml`
   (flannel's default matches the CIDR above)
4. This single node must also run workloads: remove the
   control-plane taint
5. Prove it: Pod `bootstrap-check` (image `nginx:1-alpine`) in
   default must reach Running, and the node must be Ready

## Acceptance criteria

- [ ] Cluster up; `~/.kube/config` present and working
- [ ] `init-command.sh` holds the kubeadm init command with the CIDR
- [ ] Node Ready, control-plane taint removed
- [ ] flannel and CoreDNS Running; `bootstrap-check` Running

## Hints

<details><summary>Hint 1: the init and the aftermath</summary>
`kubeadm init --pod-network-cidr=10.244.0.0/16`. Its output TELLS
you the next steps verbatim: mkdir ~/.kube, cp admin.conf, chown.
If a preflight check complains about swap: `swapoff -a`. If init
fails half-way, `kubeadm reset -f` and retry.
</details>

<details><summary>Hint 2: NotReady until CNI</summary>
The node sits NotReady and CoreDNS Pending until a CNI runs; that
is normal, apply the flannel manifest and watch
`kubectl get nodes -w`. Taint removal:
`kubectl taint node <name> node-role.kubernetes.io/control-plane:NoSchedule-`
(the trailing minus removes it).
</details>
