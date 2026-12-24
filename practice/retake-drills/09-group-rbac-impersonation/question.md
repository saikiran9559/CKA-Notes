# Drill 9: Grant access to a GROUP and prove it with impersonation

**Domain:** Cluster Architecture | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [Using RBAC Authorization (user-facing roles)](https://kubernetes.io/docs/reference/access-authn-authz/rbac/#user-facing-roles) | [User impersonation](https://kubernetes.io/docs/reference/access-authn-authz/authentication/#user-impersonation)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The whole app team (authenticated as group `app-team` through the
company IdP) needs to work in Namespace `project-dev`. No
certificates to issue here; groups arrive with authentication. Your
job is only authorization:

1. Bind the BUILT-IN ClusterRole `edit` to the GROUP `app-team`,
   effective ONLY inside `project-dev` (RoleBinding named
   `app-team-edit`)
2. Bind the BUILT-IN ClusterRole `view` to the same group for the
   WHOLE cluster (ClusterRoleBinding named `app-team-view`)
3. Prove all of it with kubectl impersonation and save the exact
   commands you used into `/opt/course/r9/checks.sh` (one per
   line), covering:
   - a member CAN create deployments in project-dev
   - a member CAN list pods in kube-system (view, read-only)
   - a member CANNOT delete pods in kube-system
   - a member CANNOT read secrets in kube-system (view excludes
     secrets)

## Acceptance criteria

- [ ] RoleBinding app-team-edit: ClusterRole edit -> Group app-team in project-dev
- [ ] ClusterRoleBinding app-team-view: ClusterRole view -> Group app-team
- [ ] All four impersonation checks return the expected yes/no
- [ ] checks.sh holds impersonation commands (--as + --as-group)

## Hints

<details><summary>Hint 1: subjects of kind Group</summary>
`k -n project-dev create rolebinding app-team-edit --clusterrole=edit --group=app-team`
and
`k create clusterrolebinding app-team-view --clusterrole=view --group=app-team`.
RoleBinding + ClusterRole = cluster-defined permissions, namespace-
scoped grant; the same pattern as users and SAs, just kind: Group.
</details>

<details><summary>Hint 2: impersonating a group member</summary>
`k auth can-i create deployments -n project-dev --as=anyone --as-group=app-team`.
The username is irrelevant; --as is still required syntactically.
Fun fact: view deliberately excludes Secrets, because reading a
Secret can escalate to the SA tokens inside it.
</details>
