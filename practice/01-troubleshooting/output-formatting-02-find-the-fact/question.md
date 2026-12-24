# Scenario 02: Hunt three facts across the cluster

**Domain:** output-formatting | **Difficulty:** Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Setup scattered objects across namespaces `east`, `west`, and
`north`. Answer three questions, each into its own file:

1. Exactly one deployment in the cluster still runs the outdated
   image `nginx:1.19.1`. Write the NAMESPACE it lives in to
   `/root/old-image-ns.txt`.
2. Write the name of the NODE where pod `target-pod` (namespace
   `east`) is running to `/root/node.txt`.
3. Count the pods carrying label `team=ops` across ALL namespaces;
   write just the number to `/root/count.txt`.

## Acceptance criteria

- [ ] old-image-ns.txt: the right namespace, nothing else
- [ ] node.txt: the node actually running target-pod
- [ ] count.txt: the right number

## Hints

<details><summary>Hint 1: finding by image</summary>
Images live in the pod template; list every deployment's image
cluster-wide and grep:
`k get deploy -A -o custom-columns="NS:.metadata.namespace,IMAGE:.spec.template.spec.containers[0].image" | grep 1.19.1`
(or `k get deploy -A -o wide | grep 1.19.1`).
</details>

<details><summary>Hint 2: facts 2 and 3</summary>
2: the node is a single field: jsonpath `.spec.nodeName` (or read
the NODE column of `-o wide`).
3: `-l team=ops -A --no-headers | wc -l`; the --no-headers matters
or you count the header row too.
</details>
