# Q16 walkthrough: Service without endpoints, plus an ExternalName bridge

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A ClusterIP Service is only a selector plus a port mapping. The
endpoints controller matches `spec.selector` against pod labels; the
matches become the endpoints list. Empty endpoints therefore ALWAYS
mean a selector/label mismatch (or no ready pods), never a network
problem. But endpoints are only half the path: traffic then lands on
`targetPort` inside the pod, so a wrong targetPort gives you a
service WITH endpoints that still refuses connections. This service
has BOTH faults, which is why you verify the full chain, not just the
first fix. ExternalName is the opposite extreme: no selector, no
endpoints, no proxying at all; cluster DNS simply returns a CNAME to
an external hostname.

## Step 1: confirm the symptom

```bash
kubectl -n project-portal exec portal-client -- wget -qO- -T2 portal-svc
```

Expected: timeout, no response. The client, service name, and DNS all
resolve (wget would say "bad address" otherwise), so the question is
whether anything stands BEHIND the service.

## Step 2: check the endpoints

```bash
kubectl -n project-portal get endpoints portal-svc
```

Expected: `<none>`. Empty endpoints means the selector matches no
ready pod. Next, compare the two sides of that match.

## Step 3: compare selector against pod labels

```bash
kubectl -n project-portal get pods --show-labels
kubectl -n project-portal get svc portal-svc -o yaml
```

Expected: pods carry `app=portal-api`, but the service selector says
`app: portal-apii` (typo). And while you are in the YAML, note the
second fault: `targetPort: 8080`, but nginx listens on 80. Fixing
only the selector would populate endpoints, yet wget would then get
connection refused on 8080. Both must change.

## Step 4: patch the service (not the Deployment)

```bash
kubectl -n project-portal patch svc portal-svc --type merge -p '
spec:
  selector:
    app: portal-api
  ports:
  - port: 80
    targetPort: 80
'
```

Expected: `service/portal-svc patched`. The task forbids touching the
Deployment, so the service moves toward the pods, never the other way
around. A merge patch on spec replaces the selector and the ports
list in one shot; `kubectl edit svc` works just as well.

## Step 5: prove the data path works

```bash
kubectl -n project-portal get endpoints portal-svc
kubectl -n project-portal exec portal-client -- wget -qO- -T 2 portal-svc | head -4
```

Expected: endpoints now shows a pod IP with `:80`, and wget returns
the nginx welcome page. Endpoints populated AND payload served: both
faults are gone.

## Step 6: create the ExternalName service

```bash
kubectl -n project-portal create service externalname legacy-db \
  --external-name db.legacy.example.com
```

Expected: `service/legacy-db created`. This is pure DNS: queries for
`legacy-db.project-portal.svc.cluster.local` get a CNAME to
`db.legacy.example.com`. No selector, no endpoints, no kube-proxy
involvement, which is why a one-line imperative command is enough.

## Step 7: eyeball and verify

```bash
kubectl -n project-portal get svc
bash lab.sh verify
```

Expected: `portal-svc` as ClusterIP with port 80, `legacy-db` as
ExternalName with EXTERNAL-IP `db.legacy.example.com`. Then the
grader confirms endpoints, an untouched Deployment, and the
ExternalName spec.

## What to remember for the exam

- Debug a dead service in this order: exec a client -> get endpoints
  -> compare selector with `--show-labels` -> check targetPort
  against the container's real listen port.
- Empty endpoints = label/selector mismatch. Endpoints present but
  connection refused = wrong targetPort. Know which symptom maps to
  which fault.
- When told not to modify the workload, fix the Service to match the
  pods; never relabel pods to match a broken service.
- After any service fix, re-test from a CLIENT pod; `get endpoints`
  alone cannot prove the targetPort is right.
- ExternalName is a DNS CNAME only:
  `kubectl create service externalname <name> --external-name <host>`,
  no selector, no endpoints to check.
