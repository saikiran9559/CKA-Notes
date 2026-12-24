# Drill 3-1: The kubeconfig that lies twice

**Domain:** Cluster Architecture | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [Organizing Cluster Access Using kubeconfig Files](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/) | [Configure Access to Multiple Clusters](https://kubernetes.io/docs/tasks/access-application-cluster/configure-access-multiple-clusters/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

A colleague prepared `/root/exam-config.yaml` for an audit account
and swears it worked "on their machine". It does not:

```bash
kubectl --kubeconfig /root/exam-config.yaml get nodes   # fails
```

1. Fix the file IN PLACE until `get nodes` works with it. There is
   MORE THAN ONE fault; fixing the first reveals the next, so read
   each new error message fresh.
2. Constraints:
   - do not replace the file with a copy of admin.conf; the context
     name `exam-ctx` and its structure must survive
   - do not touch `/root/.kube/config` or `/etc/kubernetes/`
   - your default kubectl (without --kubeconfig) must keep working
     the whole time

## Acceptance criteria

- [ ] `kubectl --kubeconfig /root/exam-config.yaml get nodes` succeeds
- [ ] current-context still `exam-ctx` (no wholesale replacement)
- [ ] /root/.kube/config untouched

## Hints

<details><summary>Hint 1: read the error, not the file</summary>
Each fault produces a DIFFERENT error class:
"unable to read certificate-authority ... no such file" = a path
inside the file is wrong; "connection refused" after that = the
server line points at the wrong port. kubectl reports only the first
blocker, so fix, rerun, repeat.
</details>

<details><summary>Hint 2: what correct looks like</summary>
Compare against a working reference WITHOUT copying it:
`kubectl config view` (your default config) shows the real server
URL (`https://<ip>:6443`). The cluster CA lives at
`/etc/kubernetes/pki/ca.crt`. `kubectl --kubeconfig <f> config view`
also parses the broken file for you, which beats reading raw YAML.
</details>
