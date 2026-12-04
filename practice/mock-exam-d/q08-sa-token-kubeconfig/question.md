# Q8: A kubeconfig for the CI bot (ServiceAccount token)

**Domain:** Cluster Architecture | **Weight:** 6% | **Time:** ~12 min
**Quick Reference:** [Configure Service Accounts for Pods](https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/) | [Using RBAC Authorization (User-facing roles)](https://kubernetes.io/docs/reference/access-authn-authz/rbac/#user-facing-roles) | [Organizing Cluster Access Using kubeconfig Files](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The CI system needs read-only cluster access to Namespace
`project-ci`, authenticated as a ServiceAccount (no client certs,
no CSRs).

1. Create ServiceAccount `ci-bot` in `project-ci`
2. Give it READ-ONLY access to `project-ci` by binding the BUILT-IN
   ClusterRole `view` with a RoleBinding named `ci-bot-view`
   (RoleBinding, not ClusterRoleBinding: the role is cluster-defined
   but the grant stays namespace-scoped)
3. Request a token for the SA valid for 1 hour and build a
   kubeconfig at `/opt/course/8/ci-bot.kubeconfig` (context
   `ci-bot@cluster`) that authenticates with that token
4. Prove with that kubeconfig: listing pods in `project-ci` works;
   creating anything is denied; listing pods in other namespaces is
   denied

## Acceptance criteria

- [ ] RoleBinding ci-bot-view -> ClusterRole view -> SA project-ci/ci-bot
- [ ] Kubeconfig authenticates as system:serviceaccount:project-ci:ci-bot via token
- [ ] get pods in project-ci: yes; create pods there: no; get pods in default: no

## Hints

<details><summary>Hint 1: built-in roles + scoped grants</summary>
`view`, `edit`, `admin` and `cluster-admin` ship with every
cluster (`k get clusterrole view`). A ROLEBINDING that references
a CLUSTERROLE grants those permissions only inside the binding's
namespace; that combination is the standard read-only pattern.
</details>

<details><summary>Hint 2: tokens without secrets</summary>
`kubectl create token ci-bot -n project-ci --duration=1h` (the
TokenRequest API; nothing is stored in a Secret). In the
kubeconfig: `kubectl config --kubeconfig=<f> set-credentials ci-bot
--token=<TOKEN>`, plus set-cluster with the CA and server from the
admin kubeconfig, set-context, use-context. Verify with
`kubectl --kubeconfig <f> auth whoami`.
</details>
