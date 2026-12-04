# CNI (Cilium) practice scenarios

Drills for the CNI layer on clusters that run Cilium (the current
KillerCoda kubeadm playgrounds). Covers the exam staples: where
CNI config lives, how to identify the plugin, and the
"cni plugin not initialized" failure signature.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | identify-the-cni | /etc/cni/net.d, agent DaemonSet, podCIDR | 8 min |
| 02 | cni-conf-missing | ContainerCreating + NotReady from a missing CNI conf | 12 min |

WARNING: scenario 02 deliberately breaks the node's CNI config;
its setup keeps a backup and "bash lab.sh cleanup" restores it. 1-node
playground recommended.

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`.
