# Q1: Upgrade the cluster with kubeadm

**Domain:** Cluster Architecture / Troubleshooting | **Weight:** 8% | **Time:** ~20 min
**Quick Reference:** [Upgrading kubeadm clusters](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/) | [Upgrading Linux nodes](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/upgrading-linux-nodes/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Upgrade target: <version>. Start your timer!`
(Setup configures the package repo for the next Kubernetes minor on
both nodes; it needs internet. If the playground is already on the
newest minor, setup tells you to skip this question.)

## Task

The cluster is one minor version behind. Upgrade it to the exact
version shown by setup (also stored in `/opt/course/1/target-version`),
following the official kubeadm upgrade procedure:

1. Upgrade the controlplane node first: kubeadm package, then
   `kubeadm upgrade plan` and `kubeadm upgrade apply`, then drain,
   kubelet + kubectl packages, restart kubelet, uncordon.
2. Then upgrade worker `node01`: kubeadm package, then
   `kubeadm upgrade node`, then drain (from the controlplane),
   kubelet + kubectl packages, restart kubelet, uncordon.

Both nodes must be Ready, schedulable, and at the target version when
you are done.

## Acceptance criteria

- [ ] `kubeadm version` on the controlplane is the target version
- [ ] Both nodes report the target kubelet version in `kubectl get nodes`
- [ ] Both nodes Ready and schedulable (uncordoned)

## Hints

<details><summary>Hint 1: where the steps are</summary>
Docs search "kubeadm upgrade" -> "Upgrading kubeadm clusters". Copy
the apt commands verbatim (apt-mark unhold, install with the exact
'1.xx.x-*' version string, apt-mark hold). The controlplane runs
`upgrade apply vX.Y.Z`, the worker runs plain `kubeadm upgrade node`
(no version argument, no plan).
</details>

<details><summary>Hint 2: common fails</summary>
Forgetting `systemctl daemon-reload` before `systemctl restart
kubelet`, forgetting to uncordon after the drain, and running
`kubeadm upgrade apply` on the worker (it must be `upgrade node`).
`kubectl drain node01 --ignore-daemonsets` runs on the CONTROLPLANE,
the package steps run ON node01 (ssh node01).
</details>
