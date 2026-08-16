# Node affinity vs taints and tolerations

When it shows up: "dedicate this node to team X", "why did my pod
land on the wrong node anyway", or a multiple-mechanism question
where you must pick the right tool. The two mechanisms answer
opposite questions and only work fully when combined.

## The core difference

| | Node affinity / nodeSelector | Taints + tolerations |
|---|---|---|
| Configured on | the POD (points at node labels) | the NODE (taint) + the pod (toleration) |
| Direction | ATTRACTS: pulls this pod toward matching nodes | REPELS: pushes non-tolerating pods away from the node |
| Controls | where THIS pod may go | which pods THIS node accepts |
| Says nothing about | other pods landing on those nodes | where the tolerating pod actually goes |

## The two gaps, and why exam questions combine them

- Affinity alone: your pod lands on the labeled node, but every OTHER
  pod may land there too. The node is targeted, not reserved.
- Taint alone: other pods are kept off, but your tolerating pod is
  merely ALLOWED on the node; the scheduler can still place it
  anywhere else. A toleration is a permission slip, not a ticket.

## Dedicated node recipe (the classic task)

Reserve node for one workload, and pin the workload to it:

```sh
k taint node <node-name> <key>=<value>:NoSchedule   # repel everyone else
k label node <node-name> <key>=<value>              # target for affinity
```

Then in the workload's pod template: a toleration for the taint
(syntax in [04-taints-and-tolerations.md](04-taints-and-tolerations.md))
AND a required node affinity or nodeSelector for the label (syntax in
[05-node-selectors-and-affinity.md](05-node-selectors-and-affinity.md)).

## Decision by question phrasing

| Question says | Use |
|---|---|
| "run only on nodes labeled X" | nodeSelector (or affinity if OR/NOT logic) |
| "prefer nodes with X" | preferred node affinity |
| "no pods without X may run on this node" | taint the node |
| "dedicate the node to this workload" | taint + toleration + affinity |
| "place on node X without the scheduler" | nodeName ([01-manual-scheduling.md](01-manual-scheduling.md)) |
