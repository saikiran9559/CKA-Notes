# Q3: Node maintenance blocked, drain keeps failing

**Domain:** Troubleshooting | **Weight:** 7% | **Time:** ~12 min
**Quick Reference:** [Specifying a Disruption Budget](https://kubernetes.io/docs/tasks/run-application/configure-pdb/) | [Safely Drain a Node](https://kubernetes.io/docs/tasks/administer-cluster/safely-drain-node/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (drain confirmed failing). Start your timer!`

## Task

`node01` needs kernel maintenance. A colleague tried
`kubectl drain node01 --ignore-daemonsets` and reports it errors
endlessly on the Pods of Deployment `checkout` in Namespace
`project-pluto`.

1. Find out WHY the eviction of those Pods is rejected (look at the
   drain error text and at the PodDisruptionBudgets in the
   Namespace)
2. Fix it so that exactly ONE PodDisruptionBudget named
   `checkout-pdb` remains, protecting the checkout Pods with
   minAvailable 2. Do not touch the Deployment itself.
3. Drain `node01` (ignore DaemonSets) and LEAVE it cordoned, the
   maintenance is still ongoing
4. All 3 checkout replicas must be Running afterwards

## Acceptance criteria

- [ ] Exactly one PDB (`checkout-pdb`, minAvailable 2) is left in project-pluto
- [ ] node01 drained and still cordoned (SchedulingDisabled)
- [ ] checkout has 3 Running replicas (they fit on the controlplane; the Deployment tolerates its taint)

## Hints

<details><summary>Hint 1: read the drain error precisely</summary>
It is not the usual "cannot evict as it would violate the pod's
disruption budget" (HTTP 429). The API returns an error because the
Pod is matched by MORE THAN ONE PodDisruptionBudget; eviction then
refuses outright. `k -n project-pluto get pdb` and compare
selectors with the Pod labels.
</details>

<details><summary>Hint 2: what a healthy end state looks like</summary>
Delete the redundant PDB(s), create/keep one named checkout-pdb
with `minAvailable: 2` and a selector matching the checkout Pods.
Then drain works: evicted Pods reschedule onto the controlplane one
by one while 2 stay available throughout.
</details>
