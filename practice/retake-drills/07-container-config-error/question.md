# Drill 7: Pod stuck in CreateContainerConfigError

**Domain:** Troubleshooting | **Difficulty:** Easy | **Time:** ~8 min
**Quick Reference:** [Configure a Pod to Use a ConfigMap](https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/) | [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (CreateContainerConfigError confirmed). Start your timer!`

## Task

Deployment `billing` in Namespace `project-bill` shows its Pods in
`CreateContainerConfigError`: not crashing, not pulling, just never
created.

1. Find out exactly WHAT the kubelet cannot resolve (the event
   says it verbatim) and write that missing object's name into
   `/opt/course/r7/missing.txt`
2. Provide it: the app expects keys `CURRENCY=EUR` and
   `ROUNDING=bankers`. Do NOT modify the Deployment.
3. Pods must reach Running on their own (no restart/rollout
   needed; the kubelet retries by itself)

## Acceptance criteria

- [ ] missing.txt names the missing ConfigMap
- [ ] The ConfigMap exists with the two dictated keys
- [ ] billing 2/2 Running; Deployment untouched

## Hints

<details><summary>Hint 1: this status is a CONFIG problem</summary>
CreateContainerConfigError = the container could not even be
CREATED because a referenced ConfigMap/Secret (or key) is missing.
`k -n project-bill describe pod <pod>` -> Events:
'configmap "..." not found'. Logs are empty: there was never a
process to log.
</details>

<details><summary>Hint 2: no rollout needed</summary>
`k -n project-bill create configmap <name> --from-literal=CURRENCY=EUR --from-literal=ROUNDING=bankers`
and wait ~30s: the kubelet retries container creation periodically
and the same Pods transition to Running by themselves.
</details>
