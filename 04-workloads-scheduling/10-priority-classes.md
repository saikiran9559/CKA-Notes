# Priority classes

When it shows up: "create a PriorityClass with value X and assign it
to a pod", or reasoning about which pod gets evicted when a node is
full. New in the 2025 course material; low daily exposure, easy
points.

## The object

Cluster-scoped (no namespace), and it HAS an imperative command:

```sh
k create priorityclass <pc-name> --value=<n> --description="<text>"
k get pc                                   # shortname works
```

Declarative:

```yaml
apiVersion: scheduling.k8s.io/v1     # its own API group
kind: PriorityClass
metadata:
  name: <pc-name>
value: 1000000                       # higher = more important
globalDefault: false                 # at most ONE class may set true
preemptionPolicy: PreemptLowerPriority   # default; or Never
```

Note `value` and friends sit at TOP level, not under spec (like
ConfigMap data, there is no spec).

## Using it in a pod

```yaml
spec:
  priorityClassName: <pc-name>
```

No priorityClassName means priority 0, unless some class is
`globalDefault: true`.

## The numbers worth knowing

- User classes: up to 1,000,000,000 (one billion).
- Built-ins above that range, reserved for system pods:
  `system-cluster-critical` (2000000000) and `system-node-critical`
  (2000001000), why kube-system pods never lose an eviction fight.

## Preemption semantics: the two preemptionPolicy values

- `PreemptLowerPriority` (the default): preempt means EVICT. When a
  pod with this policy is Pending and no node has room, the scheduler
  kills lower-priority pods on a node to free resources for it; the
  victims' describe shows `Preempted`. High priority here is a
  weapon: it takes running workloads down to get scheduled.
- `Never`: the pod's priority only affects its position in the
  scheduling QUEUE; it goes ahead of lower-priority Pending pods but
  never evicts anything running. It waits until room appears
  naturally, the "important but polite" option.

Quiz distinction: both values give the pod queue priority; only
`PreemptLowerPriority` also grants the right to evict.
