# Scenario 02: New pods stuck, node drifting NotReady

**Domain:** cni-cilium | **Difficulty:** Hard | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (fault confirmed). Start your timer!`

## Task

A pod `victim` in namespace `cnifix` is stuck in
`ContainerCreating` and will not progress. Existing pods keep
running, but NOTHING new starts on controlplane, and the node may
show NotReady.

Diagnose the root cause and repair the node so that:
- the node is (or returns to) Ready
- `victim` reaches Running

Constraint: the Cilium pods themselves are healthy; do not
reinstall or delete them.

## Acceptance criteria

- [ ] controlplane Ready
- [ ] pod victim Running
- [ ] a CNI config file exists again in /etc/cni/net.d/

## Hints

<details><summary>Hint 1: read the two event sources</summary>
`k describe po victim -n cnifix`: FailedCreatePodSandBox with CNI
wording. `k describe node controlplane` conditions:
"container runtime network not ready ... cni plugin not
initialized". Both fingers point at the node's CNI CONFIG, not at
the cilium pods.
</details>

<details><summary>Hint 2: where the config went</summary>
`ls /etc/cni/net.d/` is empty. Two valid repairs: restore the
conf file if a copy exists nearby (check /tmp), or restart the
cilium agent on this node (`k -n kube-system delete po -l
k8s-app=cilium --field-selector spec.nodeName=controlplane`): the
agent REWRITES its CNI conf on startup. containerd rechecks about
once a minute; the node flips Ready shortly after the file is back.
</details>
