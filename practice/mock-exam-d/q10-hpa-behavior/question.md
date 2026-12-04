# Q10: HPA with scaling behavior rules

**Domain:** Workloads & Scheduling | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [HorizontalPodAutoscaler (Configurable scaling behavior)](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/#configurable-scaling-behavior) | [HorizontalPodAutoscaler Walkthrough](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (metrics pipeline running). Start your timer!`
(Setup installs metrics-server for you; it is NOT part of the task.)

## Task

Deployment `api` in Namespace `project-scale` (2 replicas, cpu
requests set) needs autoscaling with protection against flapping:

1. Create an HPA named `api` (autoscaling/v2) for the Deployment:
   min 2, max 6 replicas, target 60% average CPU utilization
2. Scaling behavior:
   - scaleDown: `stabilizationWindowSeconds: 120` and a policy
     allowing at most 1 Pod per 60 seconds
   - scaleUp: a policy allowing at most 2 Pods per 60 seconds
3. Confirm the HPA reports a live CPU metric (not `<unknown>`) and
   write the output of `kubectl get hpa -n project-scale` into
   `/opt/course/10/hpa.txt`

## Acceptance criteria

- [ ] HPA api: min 2, max 6, cpu Utilization 60, targets Deployment api
- [ ] behavior blocks exactly as dictated
- [ ] HPA shows a live percentage; `hpa.txt` captured it

## Hints

<details><summary>Hint 1: v2 YAML skeleton</summary>
`k autoscale deploy api --min=2 --max=6 --cpu-percent=60 -n project-scale`
creates the metric part, but `behavior` can only be added in YAML:
edit the HPA afterwards or write autoscaling/v2 YAML from the docs
("HorizontalPodAutoscaler", section "configurable scaling
behavior").
</details>

<details><summary>Hint 2: the behavior block</summary>
```yaml
behavior:
  scaleDown:
    stabilizationWindowSeconds: 120
    policies:
    - type: Pods
      value: 1
      periodSeconds: 60
  scaleUp:
    policies:
    - type: Pods
      value: 2
      periodSeconds: 60
```
TARGETS shows `<unknown>` for ~30-60s after creation; wait before
capturing the file.
</details>
