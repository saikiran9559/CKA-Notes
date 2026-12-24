# Q17: Pods silently not created: ResourceQuota and LimitRange

**Domain:** Troubleshooting / Workloads | **Weight:** 5% | **Time:** ~10 min
**Quick Reference:** [Resource Quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/) | [Limit Ranges](https://kubernetes.io/docs/concepts/policy/limit-range/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (0 pods confirmed). Start your timer!`

## Task

Namespace `project-limited` has a ResourceQuota. Deployment
`worker` was scaled to 3 but shows `0/3` and there are NO Pods and
NO error in `kubectl get deploy`. Nothing is Pending, the Pods
simply do not exist.

1. Find the reason (it is not the scheduler) and write the exact
   failure message's first line into `/opt/course/17/reason.txt`
2. Do NOT edit the Deployment and do NOT touch the ResourceQuota.
   Instead create a LimitRange `lr-defaults` in the Namespace that
   gives containers default requests of cpu 100m / memory 64Mi and
   default limits of cpu 200m / memory 128Mi
3. Get all 3 worker Pods Running
4. Write the quota usage after the fix (the `kubectl describe
   quota` output) into `/opt/course/17/quota-after.txt`

## Acceptance criteria

- [ ] `reason.txt` names the quota rejection (failed quota / must specify requests)
- [ ] LimitRange `lr-defaults` with the dictated defaults
- [ ] Deployment untouched, 3/3 Running
- [ ] `quota-after.txt` reflects the used quota

## Hints

<details><summary>Hint 1: who swallows the pods?</summary>
When a quota sets requests/limits, every pod in the namespace MUST
declare them; pods without are rejected at ADMISSION, so they never
exist and never reach the scheduler. The rejection lives in the
ReplicaSet: `k -n project-limited describe rs` -> FailedCreate,
"must specify requests.cpu..." / "exceeded quota".
</details>

<details><summary>Hint 2: LimitRange closes the gap</summary>
A LimitRange with `defaultRequest` and `default` (limits) injects
values into containers that do not set their own, which satisfies
the quota without editing workloads. It applies on POD CREATION,
and the ReplicaSet retries with growing backoff, so either wait, or
force an instant retry WITHOUT touching the Deployment:
`k -n project-limited delete rs -l app=worker` (the Deployment
recreates the ReplicaSet immediately).
</details>
