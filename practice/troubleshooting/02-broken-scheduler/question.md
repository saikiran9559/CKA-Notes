# Scenario 02: Pods stuck Pending, no events (control plane)

**Domain:** Troubleshooting | **Difficulty:** Hard | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (fault confirmed). Start your timer!`

## Task

A deployment `sched-test` (2 replicas) was just created in the
`default` namespace. Its pods are stuck `Pending`, and
`k describe pod` shows NO events at all, not even FailedScheduling.

Investigate and fix the cluster so that:
- the responsible control plane component is healthy again
- both `sched-test` pods reach Running

Do NOT bypass the problem (no manually setting nodeName).

## Acceptance criteria

- [ ] the kube-scheduler pod in kube-system is Running and Ready
- [ ] `sched-test` shows 2/2 ready, no Pending pods
- [ ] pods were scheduled BY the scheduler (no nodeName edits)

## Hints

<details><summary>Hint 1: no events means nobody is looking</summary>
Pending WITH FailedScheduling events = scheduler alive but
unsatisfiable. Pending with NO events = nothing is even trying =
the scheduler itself is down. `k get po -n kube-system | grep sched`.
</details>

<details><summary>Hint 2: it is a static pod</summary>
`k describe po kube-scheduler-<node> -n kube-system` shows the
crash reason. The fix surface is the manifest:
`/etc/kubernetes/manifests/kube-scheduler.yaml` on the control
plane node. Look closely at the command. Save, kubelet restarts it.
</details>
