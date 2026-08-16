# Labels and selectors

When it shows up: "find all pods with env=prod and save their names
to a file", a Service with no endpoints, a ReplicaSet that refuses to
create, or writing affinity/NetworkPolicy rules. Labels are one
concept but the exam tests three different syntaxes for querying
them.

## kubectl filtering (fastest points on the exam)

```sh
k get po -l <key>=<value>                      # equality
k get po -l <key1>=<value1>,<key2>=<value2>    # comma = AND
k get po -l '<key> in (<value1>,<value2>)'     # set-based, quote it
k get po -l '<key>!=<value>'
k get po -l <key>                              # label exists at all
k get po --show-labels                         # see what is there first
k get po -A -l <key>=<value> --no-headers | wc -l   # count-style questions
```

`-l` is the short form of `--selector`; they are the same flag. Do
not confuse either with `--field-selector`, which queries object
fields, not labels; its exam use is
`k get po -A --field-selector spec.nodeName=<node-name>` to list all
pods on a node.

Add and remove labels imperatively (nodes for affinity questions,
pods for selector fixes):

```sh
k label node <node-name> <key>=<value>
k label po <pod-name> <key>=<value> --overwrite   # change existing
k label po <pod-name> <key>-                      # trailing minus = remove
```

## The two selector forms in YAML

Equality form (map of key: value, all must match):

```yaml
selector:
  matchLabels:
    <key>: <value>
```

Set-based form (operators: In, NotIn, Exists, DoesNotExist):

```yaml
selector:
  matchExpressions:
  - key: <key>
    operator: In
    values: [<value1>, <value2>]
```

## Operator sets: three places, three lists

The keyword "operator" appears in three places with different allowed
sets, and mixing them up is rejected at apply:

| Where | Allowed operators |
|---|---|
| Label selectors (`matchExpressions`) | `In`, `NotIn`, `Exists`, `DoesNotExist` |
| Node affinity (`nodeSelectorTerms`) | `In`, `NotIn`, `Exists`, `DoesNotExist`, `Gt`, `Lt` |
| Tolerations | `Equal`, `Exists` (see [06-taints-and-tolerations.md](06-taints-and-tolerations.md)) |

`Equal` does not exist in matchExpressions; its equivalent is `In`
with a single value. `Gt`/`Lt` exist only in node affinity (numeric
string comparison, e.g. a node label like cpu-count).

## Which object takes which form

| Object | Selector shape |
|---|---|
| Service `spec.selector` | plain map ONLY, no matchLabels wrapper |
| ReplicaSet / Deployment / DaemonSet / Job | `matchLabels` and/or `matchExpressions` |
| NetworkPolicy `podSelector` / `namespaceSelector` | `matchLabels` / `matchExpressions` |
| Node affinity `nodeSelectorTerms` | `matchExpressions` only |
| Pod `nodeSelector` | plain map, like Service |

The Service one is the classic trap: writing `matchLabels:` under a
Service's `spec.selector` is invalid; it takes bare `<key>: <value>`
pairs directly.

## The golden rule and its failure modes

Two different matches, often confused:

- Controllers WITH a pod template (ReplicaSet, Deployment, DaemonSet,
  Job, StatefulSet): `spec.selector` must match
  `spec.template.metadata.labels` INSIDE the same manifest. A
  mismatch is REJECTED at create
  (`selector does not match template labels`), loud and easy.
- Service: has no template. Its `spec.selector` must match the labels
  on the RUNNING PODS (i.e. the workload's template labels, in a
  different manifest). Nothing validates across objects, so a
  mismatch is created fine and silently broken:
  `k describe svc <svc-name>` shows `Endpoints: <none>`; that line is
  the diagnosis.

## One-liner worth remembering

Labels are for selecting; annotations are for attaching data nobody
selects on (build info, tool config). If a question says "record" or
"attach info", it wants an annotation: `k annotate po <pod-name>
<key>=<value>`.
