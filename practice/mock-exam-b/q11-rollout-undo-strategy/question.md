# Q11: Broken rollout: inspect, undo, harden

**Domain:** Workloads / Troubleshooting | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/) | [Rolling Back a Deployment](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-a-deployment)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (rollout confirmed stuck). Start your timer!`

## Task

Someone shipped a bad image to Deployment `orders` in Namespace
`project-release` and the rollout is stuck; some Pods are failing
to pull.

1. Write the broken image reference (the one currently failing)
   into `/opt/course/11/bad-image.txt`
2. Roll the Deployment back to the previous working revision
3. Make future rollouts safer: configure the RollingUpdate strategy
   with `maxSurge: 1` and `maxUnavailable: 0`
4. All replicas must be ready at the end

## Acceptance criteria

- [ ] `bad-image.txt` holds the failing image reference
- [ ] Deployment back on the working image, 3/3 ready
- [ ] strategy.rollingUpdate: maxSurge 1, maxUnavailable 0
- [ ] No pods of the broken ReplicaSet left

## Hints

<details><summary>Hint 1: reading the wreckage</summary>
`k -n project-release rollout status deploy orders` (stuck),
`k -n project-release rollout history deploy orders`,
`k -n project-release describe deploy orders` shows the new image;
the failing Pods show ImagePullBackOff in `k get pods`.
</details>

<details><summary>Hint 2: undo and harden</summary>
`k -n project-release rollout undo deploy orders` returns to the
previous revision. The strategy block lives at
`.spec.strategy.rollingUpdate` and only applies to FUTURE rollouts;
maxUnavailable: 0 means never go below the desired ready count.
</details>
