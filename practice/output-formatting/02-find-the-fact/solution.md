# Scenario 02 walkthrough: hunt three facts across the cluster

`solution.sh` runs the fix end to end; this file explains each step
and WHY each query shape fits the fact being hunted.

## The mental model first

Fact-finding questions decompose into three query shapes. "Which
object has property X, cluster-wide" = list the property for ALL
objects with `-A` plus custom-columns, then grep the needle. "One
field of one known object" = jsonpath with NO `.items[]`, because a
single named get returns the object itself, not a list. "How many
objects match" = label filter plus `--no-headers` plus `wc -l`.
The other thing this scenario drills is WHERE images live on a
Deployment: `.spec.template.spec.containers[...]`, the pod
template, not `.spec` directly.

## Step 1: find the deployment running nginx:1.19.1

```bash
kubectl get deploy -A \
  -o custom-columns="NS:.metadata.namespace,IMAGE:.spec.template.spec.containers[0].image" \
  | grep "nginx:1.19.1"
```

Expected: exactly one line, namespace in the first column, e.g.
`west  nginx:1.19.1`. The custom-columns dump every deployment's
namespace and image side by side, so the grep line IS the answer.
The path to memorize is `.spec.template.spec.containers[0].image`;
writing `.spec.containers` on a Deployment returns `<none>` and
sends you down a false trail.

## Step 2: write the namespace to the file

```bash
echo "west" > /root/old-image-ns.txt
```

Reading the namespace off the grep output and echoing it is fine
here because step 1 already produced it mechanically. If you want
zero eyeballing, the fully scripted alternative from solution.sh:

```bash
kubectl get deploy -A -o jsonpath='{range .items[?(@.spec.template.spec.containers[0].image=="nginx:1.19.1")]}{.metadata.namespace}{end}' > /root/old-image-ns.txt
```

## Step 3: which node runs target-pod

```bash
kubectl get po target-pod -n east -o jsonpath='{.spec.nodeName}' > /root/node.txt
```

Expected: a single node name, no newline noise. One field of one
named object means jsonpath starts at the field directly, no
`.items[]`, because `kubectl get po <name>` returns a Pod, not a
PodList. The lazy cross-check is the NODE column of
`kubectl get po target-pod -n east -o wide`.

## Step 4: count pods with label team=ops

```bash
kubectl get po -A -l team=ops --no-headers | wc -l | tr -d ' ' > /root/count.txt
```

Expected: a bare number. Two traps hide in this one-liner:
without `--no-headers` the header row inflates the count by one,
and on some systems `wc -l` pads with leading spaces, which the
`tr -d ' '` strips so the file holds only digits. A count that is
off by one is worth zero points, same as no answer.

## Step 5: eyeball, then prove it

```bash
for f in old-image-ns node count; do echo "--- $f.txt"; cat /root/$f.txt; done
bash lab.sh verify
```

Three files, three single-value answers; a two-second cat catches
a header row or an empty file before the grader does. The verify
run should come back all green.

## What to remember for the exam

- Deployment images live at `.spec.template.spec.containers[*].image`;
  the pod template indirection is the most-missed path in this
  domain.
- "Which object has X" pattern: `-A` + custom-columns of the
  discriminating field + grep. Faster and safer than opening
  objects one by one.
- Named single get returns the object itself: jsonpath without
  `.items[]`. Listing returns a List: with `.items[*]`. Mixing
  these up yields silent empty output.
- Counting: ALWAYS `--no-headers` before `wc -l`, or you are off
  by one.
- `-o wide` answers "which node" and "which image" for pods with
  zero jsonpath; keep it as the cross-check for your scripted
  answer.
