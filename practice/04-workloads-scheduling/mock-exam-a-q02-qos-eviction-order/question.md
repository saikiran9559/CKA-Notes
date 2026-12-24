# Q2: Find the Pods first to be terminated

**Domain:** Workloads & Scheduling | **Weight:** 4% | **Time:** ~6 min
**Quick Reference:** [Pod Quality of Service Classes](https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/) | [Node-pressure Eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Check all Pods in Namespace `project-odin` and find the names of those
that would probably be terminated FIRST if the nodes run out of
resources (cpu or memory).

Write those Pod names into `/opt/course/2/pods-terminated-first.txt`,
one per line.

## Acceptance criteria

- [ ] The file contains exactly the Pods with the weakest QoS guarantee, one name per line
- [ ] No other Pod names are in the file

## Hints

<details><summary>Hint 1: what decides eviction order?</summary>
Under node pressure, Kubernetes evicts Pods that use more than they
requested first. Pods with NO requests/limits at all are always
considered "over their request". Look at the QoS class.
</details>

<details><summary>Hint 2: get the QoS class per pod fast</summary>
`k get pods -n project-odin -o jsonpath="{range .items[*]}{.metadata.name} {.status.qosClass}{'\n'}{end}"`
BestEffort < Burstable < Guaranteed.
</details>
