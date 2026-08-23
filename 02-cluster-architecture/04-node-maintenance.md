# Node maintenance: cordon, drain, uncordon

When it shows up: "take node X down for maintenance", "mark the node
unschedulable", and as steps inside every cluster upgrade
([05-cluster-upgrade-kubeadm.md](05-cluster-upgrade-kubeadm.md)).

## The three commands

```sh
k cordon <node-name>     # unschedulable; RUNNING pods stay put
k drain <node-name>      # cordon + evict the pods
k uncordon <node-name>   # schedulable again
```

`k get no` shows `SchedulingDisabled` while cordoned/drained.

## Drain almost never works bare

```sh
k drain <node-name> --ignore-daemonsets --delete-emptydir-data
```

- `--ignore-daemonsets`: needed whenever any DaemonSet pod runs on
  the node (kube-proxy, CNI = always); DS pods cannot be evicted, the
  flag says leave them.
- `--force`: needed when BARE pods (no controller) run there; they
  are deleted PERMANENTLY, not rescheduled, which is why drain
  refuses without the flag. Exam questions probe exactly this: "the
  pod is gone after drain, why".
- `--delete-emptydir-data`: needed when evicted pods use emptyDir
  (its data is lost with the pod).

Controller-managed pods (Deployments, ReplicaSets) are recreated on
other nodes; that is the whole point of draining.

## The two behavior gotchas

- Drain respects PodDisruptionBudgets; a tight PDB can make drain
  hang waiting. Check with `k get pdb -A` when drain will not finish.
- Uncordon does NOT move pods back; the node just becomes eligible
  again. Pods return only when something reschedules them.
