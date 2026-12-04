# Q8: Deployment with max one Pod per node

**Domain:** Workloads & Scheduling | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Assigning Pods to Nodes (Affinity)](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/) | [Pod Topology Spread Constraints](https://kubernetes.io/docs/concepts/scheduling-eviction/topology-spread-constraints/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Implement the following in Namespace `project-tiger`:

1. Create a Deployment named `deploy-important` with 3 replicas
2. The Deployment and its Pods should have label `id=very-important`
3. First container named `container1` with image `nginx:1-alpine`
4. Second container named `container2` with image
   `registry.k8s.io/pause:3.10`
5. There should only ever be ONE Pod of that Deployment running on
   one node, use `topologyKey: kubernetes.io/hostname` for this

Because there are two schedulable situations (controlplane is
tainted) and three replicas, the result should be that the third Pod
stays Pending. In a way this scenario simulates a DaemonSet using a
Deployment with a fixed replica count.

Do NOT use nodeName or node taints/labels to force the spread.

## Acceptance criteria

- [ ] Deployment with 3 replicas, labels on Deployment AND Pod template
- [ ] Two containers with the dictated names and images
- [ ] Spread enforced via podAntiAffinity OR topologySpreadConstraints with kubernetes.io/hostname
- [ ] Exactly 2 Pods Running on distinct nodes, 1 Pod Pending

## Hints

<details><summary>Hint 1: which mechanism</summary>
Docs search "pod affinity": requiredDuringSchedulingIgnoredDuringExecution
podAntiAffinity matching the Pod's OWN label with
topologyKey kubernetes.io/hostname. topologySpreadConstraints with
maxSkew 1 and whenUnsatisfiable DoNotSchedule also works.
</details>

<details><summary>Hint 2: all 3 running?</summary>
Then your anti-affinity selector does not match the Pods' own label
(typo in matchLabels / labelSelector) and nothing is constrained.
Describe the Pending pod; the FailedScheduling event names the rule
that blocked each node.
</details>
