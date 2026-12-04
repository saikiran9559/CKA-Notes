# Q9: PriorityClass for a critical workload

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Pod Priority and Preemption](https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

In Namespace `project-power` the Deployment `api` must survive node
pressure better than the batch workloads around it.

1. List the existing PriorityClasses and find the highest value
   currently used by any NON-system class (system classes start
   with `system-`). Write that class's name and value into
   `/opt/course/9/current-highest.txt` as `name value` on one line.
2. Create a PriorityClass `power-critical` with a value exactly
   1000 higher than that one. It must NOT become the cluster
   default, and its description should mention "project-power".
3. Assign it to the Deployment `api` so that all its Pods run with
   that priority.

## Acceptance criteria

- [ ] `current-highest.txt` holds the right class name and value
- [ ] PriorityClass `power-critical`: correct value, globalDefault false
- [ ] Deployment `api` template uses priorityClassName power-critical
- [ ] Running api Pods show `.spec.priority` equal to the new value

## Hints

<details><summary>Hint 1: finding the number</summary>
`k get priorityclass` shows VALUE; exclude system-cluster-critical
and system-node-critical. Setup planted at least one non-system
class.
</details>

<details><summary>Hint 2: pods do not update in place</summary>
priorityClassName is a pod-template field: set it on the Deployment
(`k -n project-power edit deploy api`) and the rollout recreates
the Pods; the admission controller stamps `.spec.priority` with the
class value. Preemption note: if the cluster were full, the
scheduler could evict LOWER-priority pods to place these.
</details>
