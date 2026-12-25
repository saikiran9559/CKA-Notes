# Q3 walkthrough: Pod stuck in Init forever

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Init containers run to COMPLETION before any app container starts. A
pod showing `Init:0/1` is not broken in the usual sense: its init
container is running, just never exiting. Wait-for-dependency init
containers loop on purpose until something (usually a DNS name)
appears; the pod state is the dependency check doing its job. So the
fix is never to touch the init container, it is to supply the missing
dependency it waits for. The init container's own logs tell you
EXACTLY what that is, you just have to address the logs to the right
container with `-c`.

## Step 1: confirm the symptom

```bash
kubectl -n project-boot get pods
```

Expected: the `webapp-xxx` pod shows `Init:0/1` with the age climbing
and no restarts of the main container (it never started). The
`config-api` pods are Running fine next to it.

## Step 2: find the init container's name

```bash
kubectl -n project-boot describe pod <webapp-pod>
```

Expected: under `Init Containers:` one entry named
`wait-for-config`, state Running. You need this name because plain
`kubectl logs` of a pod in Init reads the wrong container.

## Step 3: read what it is waiting for

```bash
kubectl -n project-boot logs <webapp-pod> -c wait-for-config
```

Expected, repeating in a loop:

```
waiting for config-service.project-boot.svc.cluster.local to resolve...
```

That FQDN is a Service name: `config-service` in `project-boot`. The
init container polls DNS until it resolves. Does that Service exist?

```bash
kubectl -n project-boot get svc
```

Expected: no `config-service`. Root cause found: the dependency the
init container was told to wait for was never created. The task says
it must point at the running `config-api` Deployment on port 80.

## Step 4: create the missing Service

```bash
kubectl -n project-boot expose deployment config-api \
  --name=config-service --port=80
```

`expose deployment` copies the Deployment's pod selector into the
Service, so the endpoints are the config-api pods, exactly what the
grader checks. The NAME must be `config-service`, character for
character the name from the log; DNS only resolves exact names.

## Step 5: let the pod free itself

```bash
kubectl -n project-boot rollout status deploy/webapp --timeout=120s
```

Expected: completes within a few seconds. The init loop polls every
2 seconds; on the first iteration after the Service exists, nslookup
succeeds, the init container exits 0, and the kubelet starts the main
container. No pod deletion, no deployment edit, nothing else needed.

## Step 6: prove it

```bash
kubectl -n project-boot get pods
POD=$(kubectl -n project-boot get pods -l app=webapp -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-boot logs "$POD" -c wait-for-config | tail -2
bash lab.sh verify
```

Expected: webapp `1/1 Running`, the init logs end with the name
finally resolving, and describe would show the init container
Terminated with reason Completed. Verify is green.

## What to remember for the exam

- `Init:0/1` means an init container has not finished; read ITS logs
  with `kubectl logs <pod> -c <init-name>`, names via describe.
- Wait-for-X init containers looping is by design; fix the missing
  dependency (usually a Service for DNS), never the init container.
- `kubectl expose deployment <name> --name=<svc> --port=<p>` is the
  fastest way to create a Service whose selector matches an existing
  Deployment's pods.
- Service names in logs must be matched EXACTLY; DNS has no fuzzy
  matching, one typo and the pod waits forever.
- Once the dependency exists the pod recovers on its own; resist the
  urge to delete or restart anything.
