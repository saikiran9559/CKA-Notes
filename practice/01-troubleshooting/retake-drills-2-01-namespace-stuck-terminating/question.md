# Drill 2-1: The namespace that refuses to die

**Domain:** Troubleshooting | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [Finalizers](https://kubernetes.io/docs/concepts/overview/working-with-objects/finalizers/) | [Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Someone deleted Namespace `old-app` twenty minutes ago. It is still
there, phase `Terminating`, and it is blocking a redeploy.

1. Find out WHAT is keeping the namespace alive. Write the blocking
   resource to `/root/r2-1-blocker.txt` as a single line in the form
   `<resource>/<name>` (e.g. `configmap/some-name`).
2. Unblock it so the namespace disappears completely.
3. Constraints:
   - do NOT force-finalize the namespace itself (no editing
     `.spec.finalizers` on the Namespace, no raw `/finalize` API
     calls); the namespace's own `kubernetes` finalizer is the
     SYMPTOM, not the cause
   - fix the resource INSIDE, not the namespace object

## Acceptance criteria

- [ ] `/root/r2-1-blocker.txt` names the exact blocking resource
- [ ] Namespace `old-app` no longer exists
- [ ] The namespace finished on its own after you fixed the resource

## Hints

<details><summary>Hint 1: what Terminating actually waits for</summary>
`kubectl get ns old-app -o yaml`: the status conditions literally
list what remains (`SomeResourcesRemain`, `SomeFinalizersRemain`).
To enumerate leftovers yourself:
`kubectl api-resources --verbs=list --namespaced -o name | xargs -n1 -I{} kubectl get {} -n old-app --ignore-not-found`.
</details>

<details><summary>Hint 2: removing a finalizer</summary>
The leftover object carries a custom finalizer under
`metadata.finalizers`; its controller is gone, so nobody will ever
clear it. Clear it yourself:
`kubectl patch <res>/<name> -n old-app --type=merge -p '{"metadata":{"finalizers":null}}'`
(or `kubectl edit` and delete the lines). The already-pending delete
then completes and the namespace follows within seconds.
</details>
