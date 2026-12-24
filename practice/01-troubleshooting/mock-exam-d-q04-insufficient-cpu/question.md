# Q4: Pending Pod: nobody has that much CPU

**Domain:** Troubleshooting | **Weight:** 6% | **Time:** ~8 min
**Quick Reference:** [Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/) | [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (pod confirmed Pending). Start your timer!`

## Task

The Deployment `cruncher` in Namespace `project-size` is Pending.
A developer "made it fast" by giving it giant resource requests.

1. Confirm the cause from the Pod's scheduling events and write
   the event message line (the one naming the insufficient
   resource) into `/opt/course/4/reason.txt`
2. Right-size the Deployment: requests cpu `100m` / memory `128Mi`,
   limits cpu `500m` / memory `256Mi`. Do NOT simply delete the
   requests; the namespace policy requires them.
3. The Pod must be Running

## Acceptance criteria

- [ ] `reason.txt` holds the FailedScheduling message naming Insufficient cpu
- [ ] Requests and limits exactly as dictated
- [ ] cruncher 1/1 ready

## Hints

<details><summary>Hint 1: where the truth is</summary>
`k -n project-size describe pod <pod>` -> Events:
"0/2 nodes are available: 2 Insufficient cpu ...". Compare the
request with the nodes: `k describe node node01 | grep -A6 Allocatable`.
No node can ever satisfy a request bigger than its allocatable;
the pod stays Pending forever, no restarts, no errors elsewhere.
</details>

<details><summary>Hint 2: the resource block</summary>
`k -n project-size edit deploy cruncher` and replace the resources
block, or `k -n project-size set resources deploy cruncher
--requests=cpu=100m,memory=128Mi --limits=cpu=500m,memory=256Mi`.
The template change rolls a new, schedulable Pod.
</details>
