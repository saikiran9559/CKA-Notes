# Q15: Event forensics with kubectl and crictl

**Domain:** Troubleshooting | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Debugging Kubernetes Nodes With crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/) | [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

1. Write a command into `/opt/course/15/events.sh` which lists the
   events of ALL namespaces sorted by
   `.metadata.creationTimestamp`. Running the script must work.
2. Delete the Pod of Deployment `event-dummy` (Namespace `default`,
   runs on node01) with kubectl and write the events this caused
   (whole cluster) into `/opt/course/15/pod-kill.log`
3. Once the replacement Pod runs: ssh to node01, find its container
   with `crictl ps`, kill it with crictl, and write the events that
   caused into `/opt/course/15/container-kill.log`
4. In one line each, note the difference you observed in
   `/opt/course/15/finding.txt`: which actor recreated what in each
   case

## Acceptance criteria

- [ ] `events.sh` runs and sorts by creationTimestamp
- [ ] `pod-kill.log` shows scheduler/kubelet events for the replacement Pod (Scheduled/Pulled/Created/Started, Killing)
- [ ] `container-kill.log` shows the kubelet restarting the CONTAINER of the SAME pod
- [ ] `finding.txt` exists and distinguishes the two recovery paths

## Hints

<details><summary>Hint 1: the sorted events command</summary>
`kubectl get events -A --sort-by=.metadata.creationTimestamp`.
Capture a window of events right after each action; events age out
fast.
</details>

<details><summary>Hint 2: what you should see</summary>
Pod delete: the ReplicaSet creates a NEW pod name; events show
Killing (old) then Scheduled/Pulled/Created/Started (new). Container
kill via crictl: NO new pod; the kubelet notices the dead container
and restarts it in place: events show only Pulled/Created/Started
(and the RESTARTS counter increments).
</details>
