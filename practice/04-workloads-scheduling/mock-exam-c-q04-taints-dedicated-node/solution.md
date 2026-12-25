# Q4 walkthrough: dedicate node01 to the analytics team

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Dedicating a node needs BOTH halves of a pattern, because taints and
selectors answer different questions:

- the taint REPELS: everyone without a toleration stays OFF node01;
- the nodeSelector ATTRACTS: crunch pods MUST land ON node01.

A toleration alone only says "node01 is allowed"; the scheduler could
still place the pods elsewhere (here there is nowhere else, but on
bigger clusters it matters, and the exam grades the full pattern).
The plain `bystander` pod is the proof: with no toleration it is
repelled by every tainted node and stays Pending.

## Step 1: label and taint node01

```bash
kubectl label node node01 team=analytics --overwrite
kubectl taint node node01 dedicated=analytics:NoSchedule --overwrite
```

Expected: `node/node01 labeled` and `node/node01 tainted`. The label
is the attract-half target for the nodeSelector; the taint
`dedicated=analytics` with effect `NoSchedule` is the repel-half.
`--overwrite` makes both commands rerun-safe.

## Step 2: create the crunch Deployment with both halves

```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: crunch
  namespace: project-analytics
spec:
  replicas: 2
  selector:
    matchLabels: {app: crunch}
  template:
    metadata:
      labels: {app: crunch}
    spec:
      tolerations:
      - key: dedicated
        operator: Equal
        value: analytics
        effect: NoSchedule
      nodeSelector:
        team: analytics
      containers:
      - name: crunch
        image: busybox:1.36
        command: ["sh", "-c", "sleep 1d"]
EOF
```

Field by field: the toleration mirrors the taint exactly (key
`dedicated`, `operator: Equal`, value `analytics`, effect
`NoSchedule`); a mismatch in any of the four and the pods are still
repelled. `nodeSelector: {team: analytics}` matches the label from
step 1 and forces placement. The dictated spec: 2 replicas, image
`busybox:1.36`, and `sleep 1d` so the containers stay Running.

## Step 3: wait and check placement

```bash
kubectl rollout status -n project-analytics deploy/crunch --timeout=120s
kubectl get pods -n project-analytics -o wide
```

Expected: rollout succeeds and BOTH crunch pods show `node01` in the
NODE column. If they were Pending instead, the toleration would not
match the taint; if they ran on another node, the nodeSelector would
be missing: the two failure modes map exactly to the two halves.

## Step 4: prove the dedication with a plain pod

```bash
kubectl run bystander --image=nginx:1-alpine
sleep 5
kubectl get pod bystander -o wide
kubectl describe pod bystander | grep -A3 Events | tail -3
```

Expected: `bystander` is Pending with no assigned node, and the
FailedScheduling event names the untolerated taints on both nodes
(the controlplane's own taint plus `dedicated=analytics:NoSchedule`
on node01). Leave it Pending; it IS the proof the taint repels
ordinary workloads.

## Step 5: prove it

```bash
kubectl get pods -n project-analytics -o wide   # 2/2 Running on node01
kubectl get pod bystander                       # Pending
bash lab.sh verify
```

## What to remember for the exam

- Dedication = taint (repel others) PLUS nodeSelector or affinity
  (attract your pods). A toleration alone never forces placement.
- A toleration must match the taint on key, operator/value, AND
  effect; `operator: Equal` needs the value, `Exists` would not.
- Taint syntax to memorize: `kubectl taint node <n> key=value:NoSchedule`;
  removal is the same with a trailing `-`.
- Reading a Pending pod's FailedScheduling event tells you exactly
  which taints repelled it, per node.
- `--overwrite` on label and taint commands makes your work
  idempotent when you rerun under time pressure.
