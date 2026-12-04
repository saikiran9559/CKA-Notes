# Q1: Deployments create no Pods

**Domain:** Troubleshooting | **Weight:** 8% | **Time:** ~15 min
**Quick Reference:** [kube-controller-manager](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-controller-manager/) | [Troubleshooting Clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (deployment confirmed stuck at 0). Start your timer!`

## Task

Deployment `conveyor` (2 replicas) in Namespace `project-factory`
was created minutes ago, but NO ReplicaSet and NO Pods ever
appeared. `kubectl describe deployment` shows no error, kubectl
itself works fine, the scheduler is healthy.

1. Find the control plane component responsible for this symptom
   and write its name into `/opt/course/1/component.txt`
2. Diagnose WHY it is failing (check its pod state and logs in
   kube-system) and fix its manifest
3. `conveyor` must reach 2/2 ready without being recreated

## Acceptance criteria

- [ ] `component.txt` names the kube-controller-manager
- [ ] The manifest fault is fixed; the component is Running
- [ ] `conveyor` has 2/2 ready replicas (same Deployment object)

## Hints

<details><summary>Hint 1: who creates what</summary>
apiserver stores the Deployment; the CONTROLLER-MANAGER runs the
deployment/replicaset controllers that create RS and Pods; the
scheduler only places Pods that already exist. Deployment with zero
ReplicaSets = controller-manager problem.
`k -n kube-system get pods | grep controller`.
</details>

<details><summary>Hint 2: reading the crash</summary>
The pod shows CrashLoopBackOff;
`k -n kube-system logs kube-controller-manager-controlplane` ends
with a "no such file or directory" for a kubeconfig path. Compare
every *kubeconfig flag in
`/etc/kubernetes/manifests/kube-controller-manager.yaml` against the
files that actually exist in /etc/kubernetes/. More than one flag
carries the same wrong path.
</details>
