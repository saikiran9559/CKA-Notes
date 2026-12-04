# Q14: The DaemonSet that refuses to update

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~10 min
**Quick Reference:** [Perform a Rolling Update on a DaemonSet](https://kubernetes.io/docs/tasks/manage-daemon/update-daemon-set/) | [DaemonSet](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/)
**Playground:** 2-node recommended

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The DaemonSet `node-agent` in Namespace `project-agent` must be
updated from `busybox:1.36` to `busybox:1.37`.

1. Set the new image on the DaemonSet, wait 15 seconds, then count
   how many Pods already RUN the new image and write that number
   into `/opt/course/14/after-update.txt` (spoiler: the DaemonSet
   is configured so this number stays 0; understand why)
2. Change the DaemonSet's update strategy so changes roll out
   automatically, at most 1 Pod unavailable at a time
3. Make sure ALL Pods run `busybox:1.37` at the end

## Acceptance criteria

- [ ] `after-update.txt` contains 0
- [ ] updateStrategy RollingUpdate with maxUnavailable 1
- [ ] All DS Pods on busybox:1.37, DS fully rolled out

## Hints

<details><summary>Hint 1: why nothing happened</summary>
`k -n project-agent get ds node-agent -o jsonpath='{.spec.updateStrategy.type}'`
-> `OnDelete`: the template updated, but existing Pods are only
replaced when YOU delete them. That is a legitimate strategy for
agents that must never restart unsupervised; it just is not what
this task wants.
</details>

<details><summary>Hint 2: switching strategy</summary>
```yaml
updateStrategy:
  type: RollingUpdate
  rollingUpdate:
    maxUnavailable: 1
```
After the patch the controller replaces the stale Pods on its own;
`k -n project-agent rollout status ds node-agent` blocks until done.
</details>
