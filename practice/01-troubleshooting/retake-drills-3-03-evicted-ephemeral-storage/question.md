# Drill 3-3: Pods keep vanishing and the node looks fine

**Domain:** Troubleshooting | **Difficulty:** Medium | **Time:** ~12 min
**Quick Reference:** [Ephemeral storage](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/#setting-requests-and-limits-for-local-ephemeral-storage) | [Node-pressure Eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup waits until the symptom has occurred at least once; it can
take a minute.)

## Task

Deployment `logwriter` in Namespace `batch` never stays up. New pods
appear, run briefly, die; dead pods pile up. Node healthy, no OOM,
image fine, process exits happily when it runs.

1. Find out what is killing the pods. The dead pods are still there;
   read one. Write the ONE WORD status reason to
   `/root/r3-3-reason.txt` and keep the full message in mind: it
   names the resource AND the configured limit.
2. The app legitimately writes ~60Mi of working data to its scratch
   volume. Fix the deployment so the pods stop dying, keeping the
   workload's behavior unchanged (same image, same command, still
   writes its 60Mi).
3. Clean up the graveyard: no pods in `batch` may remain in a
   failed/evicted state afterwards.

## Acceptance criteria

- [ ] /root/r3-3-reason.txt says Evicted
- [ ] deployment limit raised to realistically cover the 60Mi write (>=100Mi)
- [ ] logwriter reaches ready and SURVIVES a 30s watch window
- [ ] no leftover Failed pods in the namespace

## Hints

<details><summary>Hint 1: dead pods talk</summary>
`kubectl get pods -n batch` shows the pile; pick a dead one:
`kubectl describe pod <p> -n batch` or
`kubectl get pod <p> -n batch -o jsonpath='{.status.reason}: {.status.message}'`.
Expect: "Evicted: Pod ephemeral local storage usage exceeds the
total limit of containers 20Mi." Note WHO did this: the kubelet,
not the OOM killer, and emptyDir usage counts against the
container's ephemeral-storage limit.
</details>

<details><summary>Hint 2: the fix and the sweep</summary>
Raise `resources.limits.ephemeral-storage` (and the matching
request) on the container to cover 60Mi with headroom, e.g. 200Mi.
Evicted pods are not garbage-collected immediately; sweep them:
`kubectl delete pods -n batch --field-selector=status.phase=Failed`.
</details>
