# Q16 walkthrough: the operator that may not list nodes

`solution.sh` runs the fix end to end; this file explains each step
and WHY the scope of the resource dictates the RBAC objects.

## The mental model first

RBAC denials are self-describing: the error log names the exact
subject, verb, and resource. The only real decision is scope. Nodes
are CLUSTER-scoped resources; a namespaced Role can NEVER grant
access to them, no matter what you write in it. Cluster-scoped
resource -> ClusterRole + ClusterRoleBinding, full stop. The second
graded idea is least privilege: binding cluster-admin would also
silence the error, but the verifier runs NEGATIVE checks (can the SA
delete nodes? read secrets?) and an over-grant fails them. Grant
exactly get, list, watch on nodes, and nothing else.

## Step 1: read the operator's logs

```bash
kubectl -n project-radar logs deploy/radar | tail -2
```

Expected:

```
nodes is forbidden: User "system:serviceaccount:project-radar:radar"
cannot list resource "nodes" ... at the cluster scope
```

Every token you need is in this line: the subject
(`system:serviceaccount:project-radar:radar`, the standard SA user
format `system:serviceaccount:<ns>:<name>`), the verb (`list`), the
resource (`nodes`), and the scope ("at the cluster scope"). That
last phrase is the tell that a Role will not work.

## Step 2: create the minimal ClusterRole

```bash
kubectl create clusterrole node-reader \
  --verb=get,list,watch --resource=nodes \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `clusterrole.rbac.authorization.k8s.io/node-reader created`.
The imperative command is faster and less typo-prone than YAML. The
verb list is exactly what the task dictates: get, list, watch, the
standard read-only trio; no create, no delete, no extra resources.
The dry-run-pipe-apply makes the command idempotent on reruns.

## Step 3: bind it to the ServiceAccount

```bash
kubectl create clusterrolebinding radar-node-reader \
  --clusterrole=node-reader \
  --serviceaccount=project-radar:radar \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected:
`clusterrolebinding.rbac.authorization.k8s.io/radar-node-reader created`.
Note the `--serviceaccount` format is `namespace:name`
(`project-radar:radar`), not the long `system:serviceaccount:` form:
that long form is only how SAs appear as USERS in logs and `--as`.
A ClusterRoleBinding is required because the permission must apply at
cluster scope; a RoleBinding to a ClusterRole would only grant
namespaced resources within one namespace, and nodes are not in any
namespace.

## Step 4: positive proof with can-i

```bash
kubectl auth can-i list nodes \
  --as=system:serviceaccount:project-radar:radar \
  | tee /opt/course/16/can-i.txt
```

Expected: `yes`, shown and written to the answer file in one go.
`kubectl auth can-i ... --as=...` asks the apiserver's authorizer
directly, so it proves the grant without touching the operator.

## Step 5: negative proof, the same checks the verifier runs

```bash
kubectl auth can-i delete nodes --as=system:serviceaccount:project-radar:radar || true
kubectl auth can-i get secrets -A --as=system:serviceaccount:project-radar:radar || true
```

Expected: `no` twice (can-i exits non-zero on "no", hence the
`|| true` under `set -e`). This is the least-privilege audit: if
either says yes, you granted too much, likely by binding
cluster-admin or adding extra verbs, and the question is failed even
though the operator's error is gone.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: ClusterRole with exactly nodes+get/list/watch,
binding to the right SA, positive and negative can-i results,
can-i.txt saying yes.

## What to remember for the exam

- Read the forbidden log line; it contains subject, verb, resource,
  and scope. "at the cluster scope" or a cluster-scoped resource
  (nodes, pvs, namespaces) means ClusterRole + ClusterRoleBinding.
- Two SA spellings: `--serviceaccount=ns:name` when creating
  bindings, `system:serviceaccount:ns:name` when impersonating with
  `--as` or reading logs.
- Grant the minimal verb set the error names; cluster-admin "works"
  and fails least-privilege graders.
- Always test both directions with `kubectl auth can-i`: the allowed
  action says yes, a stronger action still says no.
- `kubectl create clusterrole/clusterrolebinding` one-liners beat
  hand-written YAML under time pressure; add
  `--dry-run=client -o yaml | kubectl apply -f -` for idempotence.
