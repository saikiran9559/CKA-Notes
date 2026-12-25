# Drill 9 walkthrough: Group RBAC proved with impersonation

`solution.sh` runs the task end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Groups are not objects in Kubernetes. They arrive attached to a
request by the AUTHENTICATOR (the O= field of a client cert, OIDC
claims from an IdP); RBAC only matches the string. So there is
nothing to "create" for the group itself: authorization is just
bindings with `kind: Group` subjects. The scoping matrix this drill
burns in: a ClusterRole bound by a RoleBinding grants its
permissions in ONE namespace (cluster-defined role, namespace-scoped
grant); the same ClusterRole bound by a ClusterRoleBinding grants
them EVERYWHERE. Finally, impersonation (`--as` plus `--as-group`)
lets an admin test any identity without owning its credentials,
which is how you prove RBAC without issuing a single certificate.

## Step 1: bind edit to the group, in one namespace only

```bash
kubectl -n project-dev create rolebinding app-team-edit \
  --clusterrole=edit --group=app-team \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `rolebinding.rbac.authorization.k8s.io/app-team-edit
created`. Each piece is dictated: the name `app-team-edit` by the
task, `--clusterrole=edit` because the task says the BUILT-IN
ClusterRole (never write your own when a user-facing role fits),
`--group=app-team` to make the subject `kind: Group`, and `-n
project-dev` because a RoleBinding grants only inside its own
namespace. The dry-run-pipe-apply idiom just makes the command
rerunnable.

## Step 2: bind view to the group, cluster-wide

```bash
kubectl create clusterrolebinding app-team-view \
  --clusterrole=view --group=app-team \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `clusterrolebinding.rbac.authorization.k8s.io/app-team-view
created`. Same role-plus-group pattern, but the BINDING kind changed
to ClusterRoleBinding, so `view` now applies in every namespace. No
`-n` flag: ClusterRoleBindings are not namespaced.

## Step 3: write the four impersonation checks

```bash
cat > /opt/course/r9/checks.sh <<'EOF'
kubectl auth can-i create deployments -n project-dev --as=member --as-group=app-team
kubectl auth can-i list pods -n kube-system --as=member --as-group=app-team
kubectl auth can-i delete pods -n kube-system --as=member --as-group=app-team
kubectl auth can-i get secrets -n kube-system --as=member --as-group=app-team
EOF
```

Why this shape: `--as-group=app-team` is what actually matches the
bindings, but `--as` is still required syntactically, so any
username (`member` here) works; the string is irrelevant to the
result. The four lines map one-to-one to the task's yes/yes/no/no
list: edit writes in project-dev, view reads anywhere, view never
deletes, and view deliberately excludes Secrets.

## Step 4: run the checks and read the answers

```bash
sh /opt/course/r9/checks.sh || true
```

Expected, in order:

```
yes
yes
no
no
```

The `|| true` matters when running it as a script: `can-i` exits
non-zero on "no", and the two expected no answers would otherwise
abort a `set -e` shell. Line 4 is the interview-grade detail: `view`
excludes Secrets because reading a Secret can hand you the
ServiceAccount tokens inside it, which escalates read access to
whatever those accounts can do.

## Step 5: prove it to the grader

```bash
bash lab.sh verify
```

Expected: all green. The grader inspects both bindings' roleRef and
subjects (`ClusterRole/edit` + `Group/app-team`, `ClusterRole/view`
+ `Group/app-team`), reruns the four can-i checks with its own
impersonated identity, and confirms checks.sh holds at least four
`auth can-i ... --as-group=app-team` lines.

## What to remember for the exam

- RoleBinding vs ClusterRoleBinding decides SCOPE of the grant; the
  ClusterRole only defines the permission set. ClusterRole +
  RoleBinding = those permissions in one namespace.
- Reach for the built-in user-facing roles first: view, edit, admin,
  cluster-admin. Writing a custom Role when "edit" was asked for
  wastes minutes and risks typos.
- Groups need no object and no certificate: `--group=app-team` on
  the binding is the whole job; authentication supplies group
  membership at request time.
- Impersonation syntax: `kubectl auth can-i <verb> <resource> -n
  <ns> --as=<anyone> --as-group=<group>`. The username is required
  but arbitrary when testing a group.
- `view` excludes Secrets on purpose (token escalation); expect a
  "no" there and be ready to explain why.
