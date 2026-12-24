# Drill 3: Bring a reset worker back into the cluster

**Domain:** Cluster Architecture, Installation & Configuration | **Difficulty:** Medium | **Time:** ~12 min
**Quick Reference:** [kubeadm join](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-join/) | [kubeadm token](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-token/)
**Playground:** tile "Kubernetes" (2-node kubeadm) REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (node01 is gone from the cluster). Start your timer!`

## Task

During a botched maintenance, `node01` was reset
(`kubeadm reset`) and deleted from the cluster. The machine still
runs with kubelet and containerd installed; it just is not a
member anymore. Bring it back:

1. On the controlplane: create a NEW bootstrap token (TTL 2h) and
   write the complete join command into
   `/opt/course/r3/join-command.sh`
2. Execute the join on node01 (`ssh node01`)
3. node01 must become Ready
4. Prove it schedules: create Pod `rejoin-check`
   (image `nginx:1-alpine`, default namespace) pinned to node01 via
   nodeSelector `kubernetes.io/hostname: node01`, Running

## Acceptance criteria

- [ ] join-command.sh holds a valid kubeadm join with token and CA hash
- [ ] node01 joined and Ready, kubelet active
- [ ] rejoin-check Running on node01

## Hints

<details><summary>Hint 1: one command builds the whole thing</summary>
On the controlplane:
`kubeadm token create --ttl 2h --print-join-command` prints the full
join line (API endpoint, token, discovery-token-ca-cert-hash). Save
it, then run EXACTLY that on node01 as root.
</details>

<details><summary>Hint 2: when the join complains</summary>
"port 10250 in use" or leftover files mean the reset was incomplete:
on node01 `kubeadm reset -f` again, then rerun the join. After the
join, the controlplane needs ~30s to mark node01 Ready (CNI pods
start on it first).
</details>
