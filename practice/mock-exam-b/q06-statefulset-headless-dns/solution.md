# Q6 walkthrough: StatefulSet pods have no DNS identity

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A StatefulSet gives its pods stable per-replica DNS names
(`db-0.db.<ns>.svc.cluster.local`) ONLY through a headless Service
(`clusterIP: None`) whose name matches the StatefulSet's
`spec.serviceName`. The docs are explicit: "You are responsible for
creating this Service." Kubernetes never validates that it exists,
so the pods run perfectly while the stable network identity silently
never appears. That is this task in one line: pods fine, DNS dead,
nothing errored anywhere. The fix is never to touch the StatefulSet;
it is to create the Service the StatefulSet already points at.

## Step 1: confirm the symptom and rule out the workload

```bash
kubectl -n project-mars get pods
```

Expected: `db-0`, `db-1` Running and Ready. So this is not a
scheduling, image, or crash problem. A name that does not resolve
while the pods run points at DNS wiring, which for StatefulSets
means the headless Service.

## Step 2: find what the StatefulSet expects vs what exists

```bash
kubectl -n project-mars get sts db -o jsonpath='{.spec.serviceName}'
kubectl -n project-mars get svc
```

Expected: serviceName prints `db`, but the Service list shows NO
Service named `db`. Root cause found: the governing headless Service
was never created, so CoreDNS has nothing to build the per-pod
records `db-0.db.project-mars.svc.cluster.local` from.

## Step 3: create the headless Service

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: db                      # must equal sts .spec.serviceName
  namespace: project-mars
spec:
  clusterIP: None               # headless: per-pod A records
  selector:
    app: db
  ports:
  - port: 80
    targetPort: 80
EOF
```

Field by field:

- `name: db` is NOT a free choice: it must equal the StatefulSet's
  `spec.serviceName`, otherwise the pods' DNS subdomain still does
  not exist.
- `clusterIP: None` is what makes it headless. A normal ClusterIP
  Service would give one VIP record, not one record per pod.
- `selector: app: db` must match the pod labels (check with
  `kubectl -n project-mars get pods --show-labels` if unsure); the
  selector is how the endpoints, and therefore the A records, get
  populated.

## Step 4: scale to 3 replicas

```bash
kubectl -n project-mars scale sts db --replicas=3
kubectl rollout status -n project-mars sts/db --timeout=120s
```

Expected: `db-2` comes up and the rollout reports 3 ready replicas.
StatefulSets create ordinals in order, so the new pod is predictably
named `db-2`, which is exactly the FQDN the task asks you to prove.

## Step 5: prove the per-pod name resolves

```bash
kubectl run q6-test --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup db-2.db.project-mars.svc.cluster.local
```

Expected: an answer with the pod IP of `db-2`, no NXDOMAIN. Existing
pods did not need recreating: DNS records come from the Service plus
endpoints, so they appear as soon as the Service exists.

## Step 6: run the grader

```bash
bash lab.sh verify
```

Expected: all green: Service `db` exists and is headless with the
right selector, the StatefulSet shows 3 ready replicas, and both
`db-0...` and `db-2...` FQDNs resolve in-cluster.

## What to remember for the exam

- Per-pod DNS for a StatefulSet = headless Service named EXACTLY
  like `sts.spec.serviceName`; read that field first, never guess.
- The API does not validate serviceName; missing headless Service is
  a silent failure: pods Running, DNS NXDOMAIN, zero events.
- `clusterIP: None` is the one line that makes a Service headless;
  the selector still has to match the pod labels or no records form.
- Fix the Service, not the workload: creating it heals DNS instantly
  for already-running pods, no restarts needed.
- Per-pod FQDN pattern: `<pod>.<serviceName>.<ns>.svc.cluster.local`.
