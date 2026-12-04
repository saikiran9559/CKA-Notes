# Q16: The operator that may not list nodes

**Domain:** Cluster Architecture / Troubleshooting | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Using RBAC Authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The in-house "radar" operator (Deployment `radar`, ServiceAccount
`radar`, Namespace `project-radar`) keeps logging an authorization
error. Check its logs, then grant EXACTLY the missing permission,
nothing more:

1. Read the operator's logs to find out which resource and verbs
   it is denied
2. Create a ClusterRole `node-reader` that allows ONLY get, list
   and watch on nodes
3. Bind it with a ClusterRoleBinding `radar-node-reader` to the
   operator's ServiceAccount
4. Prove it with kubectl: write the output of
   `kubectl auth can-i list nodes --as=system:serviceaccount:project-radar:radar`
   into `/opt/course/16/can-i.txt` (it must say yes)

## Acceptance criteria

- [ ] ClusterRole `node-reader`: nodes + get/list/watch, nothing else
- [ ] ClusterRoleBinding `radar-node-reader` -> SA project-radar/radar
- [ ] The SA can list nodes but can NOT delete nodes or read secrets
- [ ] `can-i.txt` says yes

## Hints

<details><summary>Hint 1: why Role is the wrong tool</summary>
Nodes are CLUSTER-scoped resources; a namespaced Role can never
grant them. The log line names the SA in the standard format:
`User "system:serviceaccount:project-radar:radar" cannot list resource "nodes"`.
</details>

<details><summary>Hint 2: imperative one-liners</summary>
`k create clusterrole node-reader --verb=get,list,watch --resource=nodes`
`k create clusterrolebinding radar-node-reader --clusterrole=node-reader --serviceaccount=project-radar:radar`
then test with `k auth can-i ... --as=system:serviceaccount:...`.
Binding cluster-admin would "work" and fail this question.
</details>
