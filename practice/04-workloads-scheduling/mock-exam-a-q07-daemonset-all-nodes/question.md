# Q7: DaemonSet on ALL nodes, controlplane included

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [DaemonSet](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/) | [Taints and Tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
**Playground:** 2-node recommended (works on 1-node, but the lesson shows on 2)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Use Namespace `project-tiger` for the following.

Create a DaemonSet named `ds-important` with image `httpd:2-alpine`
and labels `id=ds-important` and
`uuid=18426a0b-5f59-4e10-923f-c0e078e82462` (on the DaemonSet AND on
its Pods). The Pods it creates should request 10 millicore cpu and
10 mebibyte memory. The Pods of that DaemonSet should run on ALL
nodes, controlplane included.

## Acceptance criteria

- [ ] DaemonSet `ds-important` with both labels on DS and Pod template
- [ ] Containers request cpu 10m / memory 10Mi
- [ ] One ready Pod per node, including the controlplane

## Hints

<details><summary>Hint 1: no kubectl create for DaemonSets</summary>
Generate a Deployment YAML (`k create deploy ... --dry-run=client -o yaml`),
change `kind` to DaemonSet and remove `replicas`, `strategy`, `status`.
Or copy the DaemonSet example from the docs ("daemonset").
</details>

<details><summary>Hint 2: controlplane is missing a Pod</summary>
The controlplane taint blocks it. Add a toleration for
`node-role.kubernetes.io/control-plane` with effect NoSchedule to the
Pod template; the docs DaemonSet example ships with exactly that
toleration block.
</details>
