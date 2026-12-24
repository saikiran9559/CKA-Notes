# Drill 5: kubectl is dead, but the apiserver is innocent

**Domain:** Troubleshooting | **Difficulty:** Hard | **Time:** ~15 min
**Quick Reference:** [Operating etcd clusters for Kubernetes](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/) | [Troubleshooting Clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/) | [Debugging Kubernetes Nodes With crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (apiserver confirmed unreachable). Start your timer!`

## Task

Every kubectl command fails with a connection error. Do NOT assume
the component that LOOKS dead is the one that IS broken: follow the
chain all the way down.

1. Diagnose with crictl and the container logs under
   `/var/log/pods/`. Identify the ROOT-CAUSE component (the one
   whose own config is broken, not the ones failing because of it)
   and write its name into `/opt/course/r5/root-cause.txt`
2. Write the faulty manifest line into `/opt/course/r5/fault.txt`
3. Fix it; `kubectl get nodes` must work and all controlplane
   components must be Running

## Acceptance criteria

- [ ] root-cause.txt names etcd (not the apiserver)
- [ ] fault.txt holds the broken line
- [ ] etcd and kube-apiserver Running, kubectl answering

## Hints

<details><summary>Hint 1: reading the chain</summary>
`crictl ps -a` shows the apiserver restarting AND etcd restarting.
Check the apiserver log first:
`cat /var/log/pods/kube-system_kube-apiserver*/kube-apiserver/*.log | tail`
-> "connection refused" to 127.0.0.1:2379. That is a SYMPTOM: 2379
is etcd. Now the etcd log the same way -> it exits instantly with a
file-not-found on one of its TLS flags.
</details>

<details><summary>Hint 2: the fix location</summary>
`grep crt /etc/kubernetes/manifests/etcd.yaml` and compare each
path against `ls /etc/kubernetes/pki/etcd/`. Fix the wrong one,
save, and wait: kubelet restarts etcd, THEN the apiserver stops
crashing on its own (~60s). Diagnosing upward from the data store
beats restarting the apiserver ten times.
</details>
