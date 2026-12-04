# Q4: Dedicate node01 to the analytics team

**Domain:** Workloads & Scheduling | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Taints and Tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/) | [Assign Pods to Nodes](https://kubernetes.io/docs/tasks/configure-pod-container/assign-pods-nodes/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Management dedicates `node01` exclusively to the analytics team.

1. Label `node01` with `team=analytics`
2. Taint `node01` with `dedicated=analytics:NoSchedule`
3. Create Deployment `crunch` (2 replicas, image `busybox:1.36`,
   command `sleep 1d`) in Namespace `project-analytics` that is
   BOTH allowed onto the node (toleration) AND forced onto it
   (nodeSelector on your label). Both replicas must run on node01.
4. Prove the dedication: create a plain Pod `bystander` (image
   `nginx:1-alpine`, Namespace `default`) with no special fields;
   it must end up Pending (controlplane is tainted anyway, node01
   now repels it). Leave it Pending.

## Acceptance criteria

- [ ] node01 labeled team=analytics and tainted dedicated=analytics:NoSchedule
- [ ] crunch: toleration for the taint AND nodeSelector on the label, 2/2 on node01
- [ ] bystander Pending with no assigned node

## Hints

<details><summary>Hint 1: taint vs toleration vs selector</summary>
The taint only REPELS pods without a toleration; a toleration alone
does not ATTRACT. For "must run exactly there" you need the pair:
toleration (may) + nodeSelector/affinity (must). Commands:
`k label node node01 team=analytics`,
`k taint node node01 dedicated=analytics:NoSchedule`.
</details>

<details><summary>Hint 2: toleration shape</summary>
```yaml
tolerations:
- key: dedicated
  operator: Equal
  value: analytics
  effect: NoSchedule
nodeSelector:
  team: analytics
```
Describe the Pending bystander to see both taints named in the
FailedScheduling event.
</details>
