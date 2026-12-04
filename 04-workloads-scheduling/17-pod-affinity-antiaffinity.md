# Pod affinity and anti-affinity

When it shows up: "schedule on the SAME node as pod X" (co-locate
with a cache/db), "never run two replicas on one node" (spread), or
a Pending pod whose describe says
`didn't match pod affinity/anti-affinity rules`. Docs: same page as
node affinity (`/docs/concepts/scheduling-eviction/assign-pod-node/`),
Ctrl+F "podAffinity". No imperative flag exists; generate the pod
with `k run ... $do`, then paste the block.

## The one idea

nodeAffinity matches labels on NODES; podAffinity matches labels on
OTHER PODS, then schedules relative to wherever those pods run. The
target pod's labels are the anchor: the scheduler cannot reference a
pod by name (names are unique and ephemeral), labels are the only
stable handle, same as Service selectors. Target pod unlabeled or
selector wrong = a `required` rule matches nothing = Pending forever
with FailedScheduling.

## The skeleton

```yaml
spec:
  affinity:
    podAffinity:                 # or podAntiAffinity, same anatomy
      requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchExpressions:
          - key: tier
            operator: In
            values: ["cache"]
        topologyKey: kubernetes.io/hostname
```

Evaluated in two steps: (1) find pods matching the labelSelector,
(2) allow only nodes whose `topologyKey` label VALUE equals that of
the nodes those pods run on. Anti-affinity flips step 2 to exclude.

Differences from the nodeAffinity skeleton (easy to mix up under
pressure): the rule list sits directly under required... (no
`nodeSelectorTerms`), uses `labelSelector` (not `matchExpressions`
at the top), and `topologyKey` is MANDATORY.

## topologyKey defines "together"

- `kubernetes.io/hostname`: value unique per node, so "same
  topology" = same node. The default answer for co-locate/spread
  questions.
- `topology.kubernetes.io/zone`: same zone counts as together;
  anti-affinity with this key = one replica per zone.

## Which pods count: namespaces

The labelSelector only scans the POD'S OWN namespace by default.
Add `namespaces: [<ns>, ...]` beside topologyKey to match pods
elsewhere, or `namespaceSelector` to pick namespaces by label.
"Co-locate with the redis pod in namespace data" needs this or the
rule silently matches nothing.

## preferred variant

Same split as node affinity: `preferred...` takes
`- weight: 1-100` with the rule under `podAffinityTerm`:

```yaml
      preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 100
        podAffinityTerm:
          labelSelector:
            matchLabels: {app: web}
          topologyKey: kubernetes.io/hostname
```

## The classic anti-affinity exam task

"Deployment with N replicas, no two on the same node": in the pod
TEMPLATE, podAntiAffinity required + hostname topologyKey, with the
labelSelector matching the deployment's OWN pod labels (the pod
repels copies of itself):

```yaml
      podAntiAffinity:
        requiredDuringSchedulingIgnoredDuringExecution:
        - labelSelector:
            matchLabels: {app: web}    # = the template's own labels
          topologyKey: kubernetes.io/hostname
```

Consequence worth knowing: replicas > nodes leaves the surplus pods
Pending (with `required`); `preferred` spreads best-effort instead.
This is how one pod-per-node is done WITHOUT a DaemonSet when the
count is fixed.

## Gotchas

- "IgnoredDuringExecution" here too: label changes after placement
  move nothing.
- Self-reference bites creators: a required podAffinity toward a
  label that only the pod itself carries can never schedule the
  first pod. Co-location questions anchor on the OTHER workload's
  labels; spreading anchors on your own.
- Required pod affinity/anti-affinity is scheduling-time work scanning
  existing pods; on real clusters large-scale use is a performance
  concern, not an exam one.
- Attract/repel pods, not nodes: for "keep pods OFF a node" the tool
  is a taint ([07-taints-and-tolerations.md](07-taints-and-tolerations.md));
  for node placement by node labels it is
  [08-node-selectors-and-affinity.md](08-node-selectors-and-affinity.md).
