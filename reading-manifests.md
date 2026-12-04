# How to read ANY kind's definition file

Every Kubernetes manifest in the docs, no matter how exotic the
kind, is the same four-part skeleton wearing different clothes.
Learn the skeleton once and an unfamiliar example stops being a
wall of YAML and becomes three fields you actually need to read.

## The universal skeleton

```yaml
apiVersion: <group>/<version>   # which API serves this kind
kind: <Kind>                    # what type of object
metadata:                       # identity: same fields for EVERY kind
  name: ...
  namespace: ...                # absent on cluster-scoped kinds
  labels: {}
  annotations: {}
spec:                           # DESIRED state: the only part that
  ...                           # differs per kind; 100% of the
                                # reading effort goes here
status: {}                      # OBSERVED state: written by
                                # controllers, NEVER by you; delete
                                # it from any YAML you copy
```

Corollaries that save time:

- Only `spec` deserves study. `apiVersion`/`kind` you copy,
  `metadata` you already know, `status` you ignore.
- `$do` generators emit `status: {}` and `creationTimestamp: null`;
  both are noise, leaving them in is harmless.

## Decoding apiVersion

`<group>/<version>`, except the original core group whose name is
the empty string, so it shows as just `v1`:

| apiVersion | group | examples |
|---|---|---|
| v1 | core ("") | Pod, Service, ConfigMap, PV, PVC, Namespace |
| apps/v1 | apps | Deployment, ReplicaSet, StatefulSet, DaemonSet |
| batch/v1 | batch | Job, CronJob |
| networking.k8s.io/v1 | networking | Ingress, NetworkPolicy |
| rbac.authorization.k8s.io/v1 | rbac | Role, RoleBinding, ClusterRole |
| storage.k8s.io/v1 | storage | StorageClass |

Never guess it; ask:

```sh
k api-resources | grep -i <kind>     # group, scope, shortname
k explain <kind> | head -3           # prints the exact apiVersion
```

Wrong apiVersion is a classic planted fault (ReplicaSet with v1,
Ingress with the retired extensions/v1beta1): the error
`no matches for kind X in version Y` means fix THIS line.

## Decoding spec: the one command that replaces scrolling

```sh
k explain deploy.spec                      # one level, with docs text
k explain deploy.spec.strategy             # drill into any path
k explain deploy.spec --recursive | less   # the whole field tree, no prose
k explain pod.spec.containers --recursive
```

`--recursive` shows every legal field and its type in tree form;
it is the fastest way to answer "what is this field called and
where does it nest" without the browser. Types read as: `<string>`,
`<integer>`, `<Object>` (more fields inside), `<[]Object>` (a LIST
of objects, YAML `-` items), `<map[string]string>` (free key-value
pairs, like labels).

## Pattern 1: controllers wrap a pod

The single most useful decoding insight: every workload controller
spec is a thin wrapper around a pod definition.

```yaml
kind: Deployment
spec:                      # deployment's own fields
  replicas: 3
  selector:
    matchLabels: {app: web}
  template:                # <- from here down it is JUST A POD
    metadata:
      labels: {app: web}   # must satisfy the selector above
    spec:                  # = pod.spec, everything you know applies
      containers: [...]
```

So a Deployment is ~4 lines of new knowledge, the rest is Pod. The
same holds for ReplicaSet, DaemonSet, StatefulSet (plus
serviceName + volumeClaimTemplates), Job (plus completions/
backoffLimit, restartPolicy Never), and CronJob, which wraps a Job
which wraps a pod, giving the triple nesting that scares people:

```yaml
kind: CronJob
spec:
  schedule: "*/5 * * * *"
  jobTemplate:             # a Job spec...
    spec:
      template:            # ...wrapping a pod template
        spec:
          containers: [...]
          restartPolicy: OnFailure
```

Reading rule: find `template:`, mentally snip there, read the
bottom half as a plain pod, then study the few wrapper fields.

## Pattern 2: selectors pair with labels

Wherever a kind refers to OTHER objects, it does so by label
selector, and the match must hold or nothing happens (silently):

- workload `spec.selector.matchLabels` <-> `template.metadata.labels`
- Service `spec.selector` <-> pod labels (no endpoints when wrong)
- NetworkPolicy `podSelector`/`namespaceSelector` <-> pod/ns labels

When a docs example contains two label blocks, that pairing IS the
point of the example; check those first when something is broken.

## Pattern 3: lists of named objects

Most `spec` sub-structures are `<[]Object>` lists whose items have
a `name`. Containers, volumes, ports, env, rules: all the same
shape, and cross-references go by those names:

```yaml
  containers:
  - name: app
    volumeMounts:
    - name: data          # refers to...
      mountPath: /x
  volumes:
  - name: data            # ...this entry, by name
    emptyDir: {}
```

A `-` starts a new item; fields without `-` at the same indent
belong to the item above. Half of all YAML bugs are a missing or
extra `-` (the AND/OR flip in NetworkPolicy peers is exactly this).

## Reading a docs example in 60 seconds (the method)

1. Skim `apiVersion` + `kind`: copy, never study.
2. Skip metadata.
3. In `spec`, find `template:` if present and mentally snip: below
   it is a pod you already know.
4. What is left above/around the template is the kind's actual
   content, usually 3-6 fields. THOSE are what the docs page is
   teaching; read only them.
5. Copy the whole example into vim, edit names/images/numbers,
   delete what the task does not need, `k apply --dry-run=server -f`
   to validate, then apply.

Deleting from a complete working example beats assembling from
memory every time: the exam rewards correct, not hand-typed.

## When explain is not enough: the API reference

Each docs page's sidebar links an API reference (the `</>` entries,
like "Pod API reference"). It lists every field with types and
defaults, more complete than explain's prose but slower to scan.
Use it for the rare "what are the legal values of this enum"
moment; use `k explain` for everything else.

## Drill (10 minutes, pays for itself)

Pick a kind you have never written: CronJob or StatefulSet. Without
the docs: `k explain <kind>.spec --recursive | less`, sketch the
skeleton on paper, then `k create <kind> ... $do` (if a generator
exists) and compare. The point is noticing how little NEW surface
each kind really has once the skeleton and the three patterns are
subtracted.
