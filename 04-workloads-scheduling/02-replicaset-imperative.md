# ReplicaSet: no imperative command, and the apiVersion trap

## There is no `kubectl create replicaset`

`kubectl api-resources` lists `rs`, but the imperative generators
only cover deployment, pod (via run), job, cronjob and a few others
(check with `kubectl create --help`). When a question demands a bare
ReplicaSet, generate a Deployment skeleton and edit it:

```sh
k create deploy web --image=nginx --replicas=3 $do > rs.yaml
```

Then change two things in the file:

- `kind: Deployment` to `kind: ReplicaSet`
- delete the `strategy:` block if present (ReplicaSets do not have it)

The generator's selector/labels wiring is already valid, which kills
the classic hand-typing failure: `spec.selector.matchLabels` not
matching `spec.template.metadata.labels` (that mismatch errors on
create).

## The apiVersion trap

ReplicaSet lives in the `apps` API group:

```yaml
apiVersion: apps/v1   # NOT v1
kind: ReplicaSet
```

With plain `v1` the apiserver rejects it:
`no matches for kind "ReplicaSet" in version "v1"` (only the old
ReplicationController lives in bare v1, which is why exam questions
love this swap).

Do not recall apiVersions, look them up in the terminal:

```sh
k api-resources | grep -i replicaset   # APIVERSION column: apps/v1
k explain rs | head -3                 # VERSION: apps/v1
```

## The kind casing trap

`kind` is case-sensitive: `Replicaset` and `replicaSet` fail with the
SAME error as the wrong apiVersion
(`no matches for kind "Replicaset" in version "apps/v1"`), which
sends people hunting the apiVersion when the typo is in kind. Correct
casing is UpperCamel with every word capitalized: `ReplicaSet`,
`DaemonSet`, `StatefulSet`, `ConfigMap`, `NetworkPolicy`,
`PersistentVolumeClaim`. When unsure, `k api-resources` prints the
KIND column with exact casing, and generating with `$do` never gets
it wrong, another reason to not hand-type headers.

Rough hook: workload controllers ride in `apps/` (Deployment,
ReplicaSet, DaemonSet, StatefulSet); primitive objects ride bare `v1`
(Pod, Service, ConfigMap, Secret, PV, PVC). Jobs and CronJobs are in
`batch/v1`, Ingress and NetworkPolicy in `networking.k8s.io/v1`,
Gateway API resources in `gateway.networking.k8s.io/v1`.
