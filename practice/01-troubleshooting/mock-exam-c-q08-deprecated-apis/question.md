# Q8: The manifest from 2018

**Domain:** Troubleshooting / Workloads | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Deprecated API Migration Guide](https://kubernetes.io/docs/reference/using-api/deprecation-guide/) | [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

A team unearthed `/opt/course/8/legacy-app.yaml` from an old wiki
and `kubectl apply` refuses it. Modernize the file IN PLACE so it
applies cleanly to this cluster, changing as little as possible:

1. Fix every API/schema problem the current cluster rejects
2. Apply it; Deployment `legacy-app` in Namespace `project-legacy`
   must reach 2/2 ready
3. Keep the original intent: same name, namespace, replicas,
   labels, image and ports

## Acceptance criteria

- [ ] `legacy-app.yaml` applies cleanly (current apiVersion, required fields added)
- [ ] Deployment 2/2 ready with the original labels/image/port
- [ ] The file still contains the fix (verify re-applies it)

## Hints

<details><summary>Hint 1: read what the apiserver says</summary>
`k apply -f legacy-app.yaml` errors are literal:
"no matches for kind Deployment in version extensions/v1beta1"
means the apiVersion is gone (Deployments live in apps/v1 since
1.16). The follow-up error names the next problem: apps/v1 REQUIRES
spec.selector, and it must match the template labels.
</details>

<details><summary>Hint 2: finding current schemas fast</summary>
`k explain deployment --api-version=apps/v1 | head`, or
`k create deploy x --image=y --dry-run=client -o yaml` as a modern
reference skeleton to compare field by field.
</details>
