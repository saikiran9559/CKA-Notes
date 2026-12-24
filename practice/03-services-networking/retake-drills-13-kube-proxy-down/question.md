# Drill 13: Pods fine, Services dead

**Domain:** Services & Networking / Troubleshooting | **Difficulty:** Hard | **Time:** ~14 min
**Quick Reference:** [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/) | [Virtual IPs and Service Proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/) | [Perform a Rollback on a DaemonSet](https://kubernetes.io/docs/tasks/manage-daemon/rollback-daemon-set/)
**Playground:** tile "Kubernetes" (2-node kubeadm) REQUIRED, kube-proxy based (setup checks)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (service VIP confirmed dead, pod IP confirmed alive). Start your timer!`

## Task

Users report every Service in the cluster timing out. Strange
detail from monitoring: connecting to Pod IPs DIRECTLY works fine.
A colleague "updated something" in kube-system before vanishing.

1. Reproduce both symptoms yourself against Service `probe`
   (ClusterIP) and its Pod in Namespace `project-net`, then write
   the name of the broken kube-system component into
   `/opt/course/r13/component.txt`
2. Find out WHY it is broken and restore it WITHOUT writing the
   image tag by hand: roll the component back to its previous
   working revision
3. The Service VIP must answer again (kube-proxy resyncs its rules
   on startup; give it ~30s)

## Acceptance criteria

- [ ] component.txt names kube-proxy
- [ ] kube-proxy DaemonSet restored via rollback, pods Running on all nodes
- [ ] curl to the probe Service's ClusterIP works again from the controlplane

## Hints

<details><summary>Hint 1: the symptom split is the fingerprint</summary>
Pod IP works + ClusterIP dead = nothing wrong with your app or CNI;
the VIP translation layer is gone. That layer is kube-proxy
(iptables/ipvs rules). Check its pods:
`k -n kube-system get ds,pods | grep kube-proxy` ->
ImagePullBackOff on a tag that does not exist.
</details>

<details><summary>Hint 2: rollback, not retype</summary>
`k -n kube-system rollout history ds kube-proxy` shows two
revisions. `k -n kube-system rollout undo ds kube-proxy` returns to
the working image without you knowing it. After the pods run,
kube-proxy rewrites the KUBE-SERVICES chains on its sync loop;
`iptables-save | grep probe` fills up again.
</details>
