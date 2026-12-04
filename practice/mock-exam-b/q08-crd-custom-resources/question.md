# Q8: CRDs and custom resources

**Domain:** Cluster Architecture | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Custom Resources](https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/) | [Extend the API with CustomResourceDefinitions](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The platform team ships a CustomResourceDefinition at
`/opt/course/8/crd.yaml` (group `ops.rebels.org`, kind `Backup`).

1. Install the CRD into the cluster
2. Using `kubectl explain`, write the documentation of
   `backups.spec` (the full explain output) into
   `/opt/course/8/spec-fields.txt`
3. Create a Backup resource named `nightly-db` in Namespace
   `project-saturn` with `spec.target: postgres` and
   `spec.schedule: "0 2 * * *"`
4. Write the names of ALL CRDs of group `ops.rebels.org` (one per
   line) into `/opt/course/8/crds.txt`

## Acceptance criteria

- [ ] CRD `backups.ops.rebels.org` Established
- [ ] `spec-fields.txt` holds the kubectl explain output for backups.spec
- [ ] Backup `nightly-db` exists with the dictated target and schedule
- [ ] `crds.txt` lists the group's CRDs

## Hints

<details><summary>Hint 1: discovering a new API</summary>
After `k apply -f crd.yaml`: `k get crd | grep rebels`,
`k api-resources | grep -i backup` shows the new kind and its
shortnames; `k explain backups.spec` works as soon as the CRD is
Established (the schema comes from openAPIV3Schema).
</details>

<details><summary>Hint 2: the instance</summary>
A custom resource is plain YAML: apiVersion `ops.rebels.org/v1`,
kind `Backup`, metadata with name+namespace, then the spec fields
from the explain output. Filtering CRDs by group:
`k get crd -o name | grep ops.rebels.org`.
</details>
