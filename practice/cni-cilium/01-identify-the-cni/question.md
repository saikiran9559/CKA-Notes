# Scenario 01: Identify and document this cluster's CNI

**Domain:** cni-cilium | **Difficulty:** Easy-Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Document the networking layer of this cluster into four files:

1. `/root/cni-name.txt`: the name of the CNI plugin in use (one
   word, lowercase).
2. `/root/cni-conf.txt`: the FULL PATH of the CNI network
   configuration file on controlplane.
3. `/root/pod-cidr.txt`: the podCIDR assigned to the controlplane
   node object.
4. `/root/agents.txt`: how many CNI agent pods are READY (the
   number from the agent DaemonSet).

## Acceptance criteria

- [ ] cni-name.txt names the plugin running here
- [ ] cni-conf.txt is a real file in the CNI config directory
- [ ] pod-cidr.txt matches the node's .spec.podCIDR
- [ ] agents.txt matches the DaemonSet's ready count

## Hints

<details><summary>Hint 1: the two directories to know cold</summary>
CNI CONFIG lives in /etc/cni/net.d/ (the lowest-numbered file
wins); CNI BINARIES in /opt/cni/bin/. `ls /etc/cni/net.d/` names
the plugin faster than any kubectl command. Cross-check with
`k get ds -n kube-system`.
</details>

<details><summary>Hint 2: the kubectl halves</summary>
podCIDR: `k get node controlplane -o jsonpath='{.spec.podCIDR}'`.
Agent readiness: `k get ds <name> -n kube-system` READY column, or
jsonpath `.status.numberReady`.
</details>
