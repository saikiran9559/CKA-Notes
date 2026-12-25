# Q08 walkthrough: Deployment with max one Pod per node

`solution.sh` runs the fix end to end; this file explains each step
and WHY each dictated field is there.

## The mental model first

podAntiAffinity with `requiredDuringSchedulingIgnoredDuringExecution`
tells the scheduler: "do not place me in a topology domain where a Pod
matching this selector already runs". Point the selector at the Pod's
OWN label and set `topologyKey: kubernetes.io/hostname`, and the
domain becomes "one node": each Pod repels its siblings, so at most
one lands per node. With the controlplane tainted there are only 2
schedulable nodes, so 3 replicas end as 2 Running plus 1 Pending, and
that Pending Pod is the PROOF the rule works, not a failure. The
classic mistake is a selector that does not match the Pods' own label;
then nothing is constrained and all 3 run happily, which fails the task.

## Step 1: write the Deployment with anti-affinity

Generate a base with `kubectl create deploy --dry-run=client -o yaml`,
then add the second container and the affinity block; the final
manifest is:

```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: deploy-important
  namespace: project-tiger
  labels:
    id: very-important
spec:
  replicas: 3
  selector:
    matchLabels:
      id: very-important
  template:
    metadata:
      labels:
        id: very-important
    spec:
      containers:
      - name: container1
        image: nginx:1-alpine
      - name: container2
        image: registry.k8s.io/pause:3.10
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchLabels:
                id: very-important
            topologyKey: kubernetes.io/hostname
EOF
```

Reasoning about each dictated field:

- `id: very-important` sits on the Deployment metadata AND the Pod
  template, as the task demands; the Deployment selector must match
  the template.
- Two containers with the exact dictated names and images:
  `container1` / `nginx:1-alpine` and `container2` /
  `registry.k8s.io/pause:3.10`.
- The anti-affinity `labelSelector` matches `id: very-important`, the
  Pod's OWN label. That self-reference is the whole mechanism: "no
  node that already has one of us".
- `requiredDuringScheduling...` makes it a hard rule; `preferred...`
  would let the scheduler stack Pods anyway and 3 would run.
- `topologyKey: kubernetes.io/hostname` is dictated by the task; it
  defines "per node". (topologySpreadConstraints with maxSkew 1 and
  whenUnsatisfiable DoNotSchedule is the accepted alternative.)

Expected: `deployment.apps/deploy-important created`.

## Step 2: check the spread

```bash
sleep 8
kubectl get pods -n project-tiger -l id=very-important -o wide
```

Expected: 2 Pods Running on DIFFERENT nodes, 1 Pod Pending. If all 3
are Running, the labelSelector does not match the Pods' label (typo),
so no constraint applied: fix the selector.

## Step 3: read the Pending Pod's event as confirmation

```bash
kubectl -n project-tiger describe pod <pending-pod-name> | tail -5
```

Expected FailedScheduling event: 1 node had an untolerated
control-plane taint, 2 nodes didn't match the pod anti-affinity rule.
That exact wording proves the rule blocked co-location on both
schedulable nodes; the Pending state is correct and required.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: labels on Deployment and template, both containers
as dictated, spread enforced via hostname topology, exactly 2 Running
on distinct nodes and 1 Pending.

## What to remember for the exam

- "Max one Pod per node" = podAntiAffinity required rule whose
  selector matches the Pod's OWN label, topologyKey
  kubernetes.io/hostname (or topologySpreadConstraints maxSkew 1,
  DoNotSchedule).
- If all replicas run when some should be blocked, the selector does
  not match the Pods' label; that is the number one failure mode.
- A Pending Pod can be the CORRECT outcome; always read its
  FailedScheduling event to see which rule blocked which nodes.
- `required...` is a hard constraint, `preferred...` is only a hint;
  tasks that say "only ever" need the hard one.
- Remember the controlplane taint when counting schedulable nodes.
