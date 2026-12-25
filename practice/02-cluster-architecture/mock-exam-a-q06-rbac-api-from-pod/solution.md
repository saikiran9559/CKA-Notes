# Q06 walkthrough: RBAC for a ServiceAccount, then curl the API from a Pod

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A ServiceAccount is an identity; a Role is a list of permissions; a
RoleBinding glues them together, all inside ONE namespace. A Pod that
sets `serviceAccountName` gets that identity's token mounted at
`/var/run/secrets/kubernetes.io/serviceaccount/token`, and any process
in the Pod can present it as a Bearer token to the API server, which
is always reachable in-cluster at
`https://kubernetes.default.svc.cluster.local`. Everything here can be
built imperatively except the curl, which the docs page "Accessing the
API from a Pod" hands you almost verbatim. The classic trap is the
RoleBinding subject: it must be the NAMESPACED notation
`project-swan:secret-reader`, or you silently bind a SA in `default`.

## Step 1: create the ServiceAccount

```bash
kubectl -n project-swan create sa secret-reader \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `serviceaccount/secret-reader created`. The dry-run-pipe
pattern makes the command re-runnable; plain `create` errors on a
second run.

## Step 2: create the Role, tightly scoped

```bash
kubectl -n project-swan create role secret-reader \
  --verb=get --verb=list --resource=secrets \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `role.rbac.authorization.k8s.io/secret-reader created`.
Only `get` and `list`, only `secrets`: the task says "nothing more",
and the verifier checks the rule list is exactly that.

## Step 3: bind them, with the namespaced SA notation

```bash
kubectl -n project-swan create rolebinding secret-reader \
  --role=secret-reader \
  --serviceaccount=project-swan:secret-reader \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `rolebinding...created`. The `--serviceaccount` value is
`NAMESPACE:NAME`. Forget the `project-swan:` prefix and the binding
points at a SA in `default`; everything looks created but nothing
works.

## Step 4: self-check BEFORE building the Pod

```bash
kubectl auth can-i list secrets -n project-swan \
  --as=system:serviceaccount:project-swan:secret-reader
```

Expected: `yes`. This 5-second check catches the binding trap now,
instead of after minutes of debugging a 403 inside the Pod. Only
proceed on `yes`.

## Step 5: run the Pod with the ServiceAccount

```bash
kubectl -n project-swan run api-contact --image=nginx:1-alpine \
  --dry-run=client -o yaml \
  | sed '/^spec:/a\  serviceAccountName: secret-reader' \
  | kubectl apply -f -

kubectl -n project-swan wait --for=condition=Ready pod/api-contact --timeout=120s
```

`kubectl run` has no flag for the ServiceAccount, so generate the YAML
and add one line under `spec:` (in the exam, edit the file by hand
instead of the sed). Without this field the Pod uses the `default` SA
and the curl gets a 403.

## Step 6: curl the API from inside, save the JSON outside

```bash
kubectl -n project-swan exec api-contact -- sh -c \
  'TOKEN=$(cat /var/run/secrets/kubernetes.io/serviceaccount/token); \
   curl -s -k https://kubernetes.default.svc.cluster.local/api/v1/namespaces/project-swan/secrets \
   -H "Authorization: Bearer $TOKEN"' > /opt/course/6/result.json

head -5 /opt/course/6/result.json
```

Expected: the head shows `"kind": "SecretList"`. The token file is
auto-mounted; the URL path is the REST form of
`get secrets -n project-swan`. `-k` skips TLS verification; the
cleaner docs variant uses `--cacert` on the mounted CA file. The
redirect happens OUTSIDE the exec, so the JSON lands on the
controlplane node as required.

## Step 7: prove it

```bash
bash lab.sh verify
```

All checks green: SA/Role/RoleBinding wired, rule exactly get+list on
secrets, Pod using the SA, result.json containing a SecretList.

## What to remember for the exam

- Build RBAC imperatively: `create role --verb --resource`, then
  `create rolebinding --role --serviceaccount=NS:NAME`. No YAML needed.
- Always confirm with `kubectl auth can-i ... --as=system:serviceaccount:NS:NAME`
  before building anything on top of the RBAC.
- RoleBinding SA subjects are namespaced; `NS:NAME` or it binds the
  wrong account with no error.
- In-cluster API recipe: token at
  `/var/run/secrets/kubernetes.io/serviceaccount/token`, API at
  `https://kubernetes.default.svc.cluster.local`, docs page "Accessing
  the API from a Pod" has it ready to copy.
- `kubectl run` cannot set serviceAccountName; generate YAML and add
  the field.
