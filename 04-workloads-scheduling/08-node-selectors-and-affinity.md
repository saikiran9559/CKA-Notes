# Node selectors and node affinity

When it shows up: "run this pod only on nodes labeled X", "prefer SSD
nodes", or a Pending pod whose describe says
`node(s) didn't match Pod's node affinity/selector`. Docs: search
"assign pods nodes"; both the concepts page
(`/docs/concepts/scheduling-eviction/assign-pod-node/`) and the task
page have copyable YAML; Ctrl+F "requiredDuring" jumps to the affinity
example.

Both mechanisms need the node to carry the label first:

```sh
k label node <node-name> <key>=<value>
k get nodes --show-labels
```

## nodeSelector: the simple 90% answer

Plain map under pod `spec`, no operators, multiple entries AND
together:

```yaml
spec:
  nodeSelector:
    <key>: <value>
```

If the question is "schedule on the node with label disktype=ssd" and
says nothing about preferences or operators, nodeSelector is the
fastest correct answer. Reach for affinity only when the question
needs OR / NOT / Exists logic or a soft preference.

## Node affinity: the two types

- `requiredDuringSchedulingIgnoredDuringExecution`: hard rule; no
  matching node means Pending.
- `preferredDuringSchedulingIgnoredDuringExecution`: soft rule with a
  `weight` (1-100); scheduler tries, then places anywhere.

"IgnoredDuringExecution" answers a favorite quiz line: if the node's
label changes LATER, already-running pods are untouched.

The nesting is the hard part; memorize the skeleton shape or copy it
from the docs, never type it from instinct:

```yaml
spec:
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
        - matchExpressions:
          - key: <key>
            operator: In
            values:
            - <value>
```

Preferred differs below the type: it takes a weighted list with
`preference` instead of `nodeSelectorTerms`:

```yaml
      preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 1
        preference:
          matchExpressions:
          - key: <key>
            operator: In
            values:
            - <value>
```

Operators are the selector set plus `Gt`/`Lt`; see the comparison
table in [01-labels-and-selectors.md](01-labels-and-selectors.md).
`Exists` and `DoesNotExist` take no `values` list.

## OR vs AND (the semantics question)

- Multiple entries under `nodeSelectorTerms`: OR (any term matching
  is enough)
- Multiple `matchExpressions` inside ONE term: AND (all must match)

Exam phrasing "on nodes labeled A or B" therefore means either two
nodeSelectorTerms, or one term with `operator: In, values: [A, B]`
when it is the same key.

Scheduling relative to OTHER PODS (co-locate with a cache, spread
replicas) is podAffinity/podAntiAffinity, a different block with a
different skeleton:
[17-pod-affinity-antiaffinity.md](17-pod-affinity-antiaffinity.md).

## Affinity attracts, taints repel

Affinity/nodeSelector pull a pod toward nodes but do nothing to keep
OTHER pods away. Dedicating a node exclusively takes both: taint the
node (repel everyone) AND give the workload a toleration plus
affinity (allow and attract it). See
[07-taints-and-tolerations.md](07-taints-and-tolerations.md). And
[06-manual-scheduling.md](06-manual-scheduling.md)'s `nodeName`
bypasses all of this, scheduler included.
