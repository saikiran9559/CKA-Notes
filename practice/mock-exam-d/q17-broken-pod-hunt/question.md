# Q17: Hunt the broken Pods across the cluster

**Domain:** Troubleshooting | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/) | [Owners and Dependents](https://kubernetes.io/docs/concepts/overview/working-with-objects/owners-dependents/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (3 broken pods planted). Start your timer!`

## Task

Something went wrong overnight in several namespaces. Triage the
WHOLE cluster:

1. Find every Pod (all namespaces) that is unhealthy: phase
   `Failed` or `Pending`, or a container stuck in
   `CrashLoopBackOff` / `ImagePullBackOff`. Write each as
   `namespace/pod-name`, one per line, into
   `/opt/course/17/broken.txt` BEFORE touching anything
2. Delete only the STANDALONE broken Pods (the ones without an
   ownerReference to a controller)
3. Keep the broken Pod that belongs to a Job: the team wants it
   for a postmortem. Do not touch the Job either.

## Acceptance criteria

- [ ] `broken.txt` lists exactly the 3 unhealthy pods
- [ ] The two standalone broken pods are gone
- [ ] The Job's failed pod (and the Job) still exist
- [ ] No healthy workload was touched

## Hints

<details><summary>Hint 1: sweeping the cluster fast</summary>
`k get pods -A` and read the STATUS column, or target phases:
`k get pods -A --field-selector=status.phase=Failed` plus
`--field-selector=status.phase=Pending`. CrashLoopBackOff pods
have phase Running, so the STATUS column (or the waiting reason in
the containerStatuses) is what catches them.
</details>

<details><summary>Hint 2: standalone vs owned</summary>
`k get pod <p> -n <ns> -o jsonpath='{.metadata.ownerReferences}'`:
empty means standalone (safe to delete; nothing recreates it). The
Job's pod shows an ownerReference kind Job; deleting it would
destroy the postmortem evidence, and deleting the Job would cascade.
</details>
