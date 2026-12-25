# Q9 walkthrough: PriorityClass for a critical workload

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A PriorityClass is a CLUSTER-scoped object that maps a name to an
integer. When a pod is created with `priorityClassName`, the
admission controller copies the class's value into `pod.spec.priority`
at creation time; running pods never update in place. The scheduler
compares these integers: under node pressure it may PREEMPT (evict)
lower-priority pods to place a higher-priority one (the default
`preemptionPolicy` is PreemptLowerPriority). Because the field lives
in the pod template, assigning a class to a Deployment means a
template change and therefore a rollout.

## Step 1: survey the existing PriorityClasses

```bash
kubectl get pc
```

Expected: the two built-ins `system-cluster-critical` and
`system-node-critical` (values around 2 billion) plus at least one
non-system class planted by setup. The task wants the HIGHEST
non-system value, so system classes must be excluded.

## Step 2: record the highest non-system class

```bash
HIGH=$(kubectl get pc -o jsonpath='{range .items[*]}{.metadata.name} {.value}{"\n"}{end}' \
  | grep -v '^system-' | sort -k2 -n | tail -1)
echo "$HIGH" > /opt/course/9/current-highest.txt
HVAL=$(echo "$HIGH" | awk '{print $2}')
```

Expected: `current-highest.txt` holds one line like `batch-high 5000`
(`name value`, exactly the format the task dictates). The jsonpath
prints name and value per line, `grep -v '^system-'` drops the
built-ins, numeric sort on column 2 puts the biggest last. `HVAL`
now carries the number the new class must beat by exactly 1000.

## Step 3: create the new PriorityClass

```bash
kubectl apply -f - <<EOF
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: power-critical
value: $((HVAL + 1000))
globalDefault: false
description: "Critical API tier of project-power."
EOF
```

Field by field:

- `value: $((HVAL + 1000))`: the task says EXACTLY 1000 higher, so
  compute it, do not guess a round number.
- `globalDefault: false`: true would silently attach this priority
  to every new pod in the cluster that names no class; the task
  explicitly forbids that.
- `description` mentions "project-power" as required; it is
  informational only, nothing grades on it at runtime but the task
  dictates it.

Note `value` and `globalDefault` sit at the TOP level of the object,
not under spec; PriorityClass has no spec.

## Step 4: wire the class into the Deployment

```bash
kubectl -n project-power patch deploy api --type merge \
  -p '{"spec":{"template":{"spec":{"priorityClassName":"power-critical"}}}}'
kubectl rollout status -n project-power deploy/api --timeout=120s
```

Expected: `deployment "api" successfully rolled out`. The patch
touches the POD TEMPLATE, so the Deployment creates a new ReplicaSet
and replaces every pod. That replacement is the point: only pods
created AFTER the change get the priority stamped in.

## Step 5: prove the pods carry the priority

```bash
kubectl get pods -n project-power -o custom-columns=NAME:.metadata.name,PRIORITY:.spec.priority
```

Expected: every `api` pod shows the new value (HVAL + 1000) in the
PRIORITY column. If a pod showed `0` or the old value, it would be a
leftover from before the rollout, which `rollout status` already
ruled out.

## Step 6: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green: the txt file, the class value and
globalDefault, the template field, and the live pods' `.spec.priority`.

## What to remember for the exam

- PriorityClass is cluster-scoped with `value` and `globalDefault`
  at the top level; there is no spec block.
- The admission controller stamps `.spec.priority` at pod CREATION;
  to apply a class to existing workloads you must roll the pods.
- `globalDefault: true` affects every new pod in the cluster with no
  class set; leave it false unless explicitly asked.
- Exclude `system-cluster-critical` and `system-node-critical` when
  a task says "non-system"; their 2-billion values dwarf user classes.
- Preemption is the payoff: under pressure the scheduler evicts
  LOWER-priority pods to place higher-priority ones.
