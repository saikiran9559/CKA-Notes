# Q8 walkthrough: kubeconfig for a ServiceAccount token

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Three separate ideas combine into one task. First, RBAC scoping: the
built-in ClusterRole `view` DEFINES read-only permissions once,
cluster-wide, but a ROLEBINDING that references it GRANTS those
permissions only inside the binding's namespace. A
ClusterRoleBinding would leak read access to every namespace and
fail the negative checks. Second, tokens: `kubectl create token`
hits the TokenRequest API and returns a short-lived token that is
never stored in a Secret (the legacy auto-created SA token Secrets
are gone). Third, a kubeconfig is just cluster + credentials +
context glued together; the credential here is the token instead of
a client certificate, so no CSR dance is needed.

## Step 1: create the ServiceAccount

```bash
kubectl -n project-ci create sa ci-bot \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `serviceaccount/ci-bot created`. The dry-run-pipe-apply
form makes the command rerunnable; plain `create` would error on a
second run.

## Step 2: bind the built-in view role, namespace-scoped

```bash
kubectl -n project-ci create rolebinding ci-bot-view \
  --clusterrole=view --serviceaccount=project-ci:ci-bot \
  --dry-run=client -o yaml | kubectl apply -f -
```

Expected: `rolebinding.rbac.authorization.k8s.io/ci-bot-view
created`. Read the flags carefully: a RoleBinding (namespace-scoped
grant) that points at a ClusterRole (cluster-defined permission
set). `--serviceaccount` takes `namespace:name` format.

## Step 3: request a 1 hour token

```bash
TOKEN=$(kubectl -n project-ci create token ci-bot --duration=1h)
```

Expected: a long JWT in `$TOKEN`. Nothing is created in etcd; the
API server mints and signs it on the spot.

## Step 4: collect cluster facts and assemble the kubeconfig

The new kubeconfig needs the API server URL and the CA, both of
which already sit in your admin kubeconfig:

```bash
KC=/opt/course/8/ci-bot.kubeconfig
SERVER=$(kubectl config view -o jsonpath='{.clusters[0].cluster.server}')
kubectl config view --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' \
  | base64 -d > /tmp/q8-ca.crt

kubectl config --kubeconfig="$KC" set-cluster kubernetes \
  --server="$SERVER" --certificate-authority=/tmp/q8-ca.crt --embed-certs=true
kubectl config --kubeconfig="$KC" set-credentials ci-bot --token="$TOKEN"
kubectl config --kubeconfig="$KC" set-context ci-bot@cluster \
  --cluster=kubernetes --user=ci-bot
kubectl config --kubeconfig="$KC" use-context ci-bot@cluster
```

Why each piece: `--raw` is required or kubectl redacts the CA data;
`--embed-certs=true` inlines the CA so the kubeconfig is a single
portable file; `set-credentials --token` replaces the usual client
cert pair; `set-context` names the context `ci-bot@cluster` exactly
as dictated, and `use-context` makes it the default so the grader's
plain `--kubeconfig` calls work.

## Step 5: prove identity and the three access answers

```bash
kubectl --kubeconfig "$KC" auth whoami
kubectl --kubeconfig "$KC" get pods -n project-ci
kubectl --kubeconfig "$KC" auth can-i create pods -n project-ci || true
kubectl --kubeconfig "$KC" auth can-i get pods -n default || true
```

Expected: `auth whoami` reports
`system:serviceaccount:project-ci:ci-bot` (proof the token is what
authenticates). Listing pods in project-ci succeeds; both `can-i`
calls print `no` (the `|| true` only keeps the script alive, since
`can-i` exits nonzero on "no"). Read-only inside one namespace,
nothing anywhere else: exactly the RoleBinding scoping at work.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: the binding chain, token authentication as the SA,
and the yes/no/no access pattern.

## What to remember for the exam

- RoleBinding -> ClusterRole is the standard pattern: permissions
  defined once cluster-wide, granted per namespace. ClusterRoleBinding
  only when access really must span all namespaces.
- `view`, `edit`, `admin`, `cluster-admin` ship with every cluster;
  never hand-write a read-only Role when `view` exists.
- `kubectl create token <sa> -n <ns> --duration=1h` is the modern
  TokenRequest way; there is no token Secret to go look for.
- Kubeconfig assembly is always set-cluster, set-credentials,
  set-context, use-context; use `kubectl config view --raw` to pull
  the CA, and `--embed-certs=true` for a self-contained file.
- `kubectl auth whoami` and `kubectl auth can-i` are the fastest
  proofs of identity and permissions; remember `can-i` exits 1 on
  "no" in scripts.
