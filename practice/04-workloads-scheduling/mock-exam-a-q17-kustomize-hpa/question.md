# Q17: Kustomize, replace a ConfigMap scaler with an HPA

**Domain:** Workloads & Scheduling / Architecture | **Weight:** 8% | **Time:** ~15 min
**Quick Reference:** [Kustomize](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/) | [HorizontalPodAutoscaler Walkthrough](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Previously the application `api-gateway` used an external autoscaler
which reads the ConfigMap `horizontal-scaling-config`. That should
now be replaced with a HorizontalPodAutoscaler (HPA). The app is
deployed to Namespaces `api-gateway-staging` and `api-gateway-prod`
with the Kustomize config at `/opt/course/17/api-gateway`:

```
/opt/course/17/api-gateway/
├── base/
├── staging/
└── prod/
```

Using that Kustomize config, do the following:

1. Remove the ConfigMap `horizontal-scaling-config` completely
2. Add an HPA named `api-gateway` for the Deployment `api-gateway`
   with min 2 and max 4 replicas. It should scale at 50% average CPU
   utilisation
3. In prod the HPA should be the same but with max 6 replicas
4. Apply your changes for staging and prod so they are reflected in
   the cluster (the old ConfigMap must be gone from BOTH Namespaces)

## Acceptance criteria

- [ ] `kubectl kustomize` of staging and prod no longer emits the ConfigMap
- [ ] ConfigMap deleted from both Namespaces in the cluster
- [ ] HPA in staging: min 2, max 4, 50% average CPU, targets Deployment api-gateway
- [ ] HPA in prod: same but max 6
- [ ] Deployments still running in both Namespaces

## Hints

<details><summary>Hint 1: inspect before editing</summary>
`kubectl kustomize /opt/course/17/api-gateway/staging` renders the
full YAML. Remove the ConfigMap from `base/kustomization.yaml`
resources AND delete its file. Note: `kubectl apply -k` does NOT
prune; deleting it from the config leaves it in the cluster. Delete
it there too.
</details>

<details><summary>Hint 2: the prod override</summary>
Put the HPA (autoscaling/v2, metrics type Resource / cpu /
averageUtilization 50) in base. In `prod/kustomization.yaml` add a
`patches:` entry that sets `/spec/maxReplicas` to 6 (strategic merge
patch file or inline JSON6902 both work).
</details>
