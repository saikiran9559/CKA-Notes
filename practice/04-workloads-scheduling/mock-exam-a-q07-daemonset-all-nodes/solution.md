# Q07 walkthrough: DaemonSet on ALL nodes, controlplane included

`solution.sh` runs the fix end to end; this file explains each step
and WHY each dictated field is there.

## The mental model first

A DaemonSet puts exactly one Pod on every node that its Pods can
tolerate. "Every node" is therefore not automatic: the controlplane
carries the `node-role.kubernetes.io/control-plane:NoSchedule` taint,
and without a matching toleration the DaemonSet quietly runs on
workers only. Two more facts shape the fast path: there is no
`kubectl create daemonset`, so you either convert a generated
Deployment (change `kind`, drop `replicas`/`strategy`/`status`) or
copy the docs example, and the docs example already ships with exactly
the control-plane toleration this task needs. Copying from the docs is
the faster and safer route here.

## Step 1: write the DaemonSet manifest

Start from the docs DaemonSet example (search "daemonset") and adjust
names, labels, image, and resources:

```bash
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: ds-important
  namespace: project-tiger
  labels:
    id: ds-important
    uuid: 18426a0b-5f59-4e10-923f-c0e078e82462
spec:
  selector:
    matchLabels:
      id: ds-important
      uuid: 18426a0b-5f59-4e10-923f-c0e078e82462
  template:
    metadata:
      labels:
        id: ds-important
        uuid: 18426a0b-5f59-4e10-923f-c0e078e82462
    spec:
      tolerations:
      - key: node-role.kubernetes.io/control-plane
        operator: Exists
        effect: NoSchedule
      containers:
      - name: ds-important
        image: httpd:2-alpine
        resources:
          requests:
            cpu: 10m
            memory: 10Mi
EOF
```

Reasoning about each dictated field:

- Both labels (`id` and `uuid`) appear in THREE places: DaemonSet
  metadata, selector matchLabels, and Pod template labels. The task
  demands them on the DS and its Pods; the selector must match the
  template or the apply is rejected.
- The `tolerations` block is the decisive part. `operator: Exists`
  with effect `NoSchedule` lets the Pod onto the tainted controlplane.
  Without it everything looks healthy, but the controlplane has no Pod
  and the "all nodes" requirement fails.
- `requests: cpu 10m, memory 10Mi` is exactly what the task dictates:
  10 millicore and 10 mebibyte. Watch the units: `10m` not `10`,
  `10Mi` not `10M`.
- No `replicas` field exists on a DaemonSet; node count drives the
  Pod count.

Expected: `daemonset.apps/ds-important created`.

## Step 2: wait for the rollout and check placement

```bash
kubectl rollout status ds/ds-important -n project-tiger --timeout=120s
kubectl get pods -n project-tiger -l id=ds-important -o wide
```

Expected: `daemon set "ds-important" successfully rolled out`, then
one Running Pod per node in the NODE column, controlplane included.
If the controlplane row is missing, the toleration is wrong or absent:
`kubectl describe ds` and look at the Pod template to confirm.

## Step 3: prove it

```bash
bash lab.sh verify
```

All checks green: DaemonSet with both labels on DS and template,
requests 10m/10Mi, one ready Pod per node including controlplane.

## What to remember for the exam

- No `kubectl create daemonset`: convert a generated Deployment
  (kind, drop replicas/strategy/status) or copy the docs example.
- The docs DaemonSet example already contains the control-plane
  toleration; copying it solves the trap for free.
- "Run on ALL nodes" always means: check the controlplane taint and
  add `node-role.kubernetes.io/control-plane` / `Exists` /
  `NoSchedule` to the Pod template tolerations.
- Dictated labels usually belong on the object AND the Pod template;
  the selector must match the template labels exactly.
- Resource units: millicores are `m`, mebibytes are `Mi`; `10M` is a
  different quantity than `10Mi`.
