# Scenario 01 walkthrough: users cannot reach the app

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A Service is two contracts stacked on top of each other: the
SELECTOR must match pod labels (that is what fills the Endpoints
list), and the TARGETPORT must match the port the container
actually listens on (that is where the traffic lands). The two
failure modes read differently: a selector miss gives
`Endpoints: <none>` and instant connection failures; a targetPort
miss gives healthy-looking endpoints and curl TIMEOUTS, because
packets reach the pod and die at a closed port. This scenario
stacks BOTH faults, so fixing the first and declaring victory is
the trap: always re-test after each fix.

## Step 1: confirm the symptom precisely

```bash
kubectl exec client -n shop -- curl -s --max-time 2 http://web-svc
```

Expected: nothing, exit code 28 (timeout). Total outage via the
service name, from inside the same namespace, so DNS and the client
are not interesting; the task says the fault is in the Service, so
start there.

## Step 2: describe the service, read Endpoints first

```bash
kubectl describe svc web-svc -n shop
```

Expected:

```
Selector:   app=webb
Endpoints:  <none>
```

`Endpoints: <none>` is fault number one identified: no pod matches
the selector, so the service forwards to nobody. Now compare
against reality.

## Step 3: compare selector against actual pod labels

```bash
kubectl get po -n shop --show-labels
```

Expected: the web pods Running and carrying `app=web`. The selector
says `app=webb`, one letter off. The deployment is healthy and must
not be touched; the selector is what bends to the pods, not the
other way around.

## Step 4: check the ports BEFORE patching (the second fault)

```bash
kubectl get svc web-svc -n shop -o yaml | grep -A4 ports
```

Expected: `targetPort: 8080`, while nginx in the pod listens on
containerPort 80. If you fixed only the selector, endpoints would
appear and curl would STILL time out: traffic would reach the pod
on a closed port. Having found both faults, fix them in one patch.

## Step 5: patch both faults in the Service

```bash
kubectl patch svc web-svc -n shop --type=json -p '[
  {"op":"replace","path":"/spec/selector/app","value":"web"},
  {"op":"replace","path":"/spec/ports/0/targetPort","value":80}
]'
```

One JSON patch, two replace operations: selector `app` becomes
`web` (matching the pods), targetPort becomes 80 (matching nginx).
Only the Service changes, honoring the constraint; `kubectl edit
svc web-svc -n shop` fixing the same two lines is equivalent.

## Step 6: prove it

```bash
sleep 2
kubectl exec client -n shop -- curl -s --max-time 2 http://web-svc | head -4
bash lab.sh verify
```

Expected: the nginx welcome page HTML (`<!DOCTYPE html>` ...), and
verify all green: non-empty endpoints, working curl, deployment
untouched. The short sleep lets the endpoint controller repopulate
after the patch.

## What to remember for the exam

- Service debugging order: describe the service, read Endpoints
  FIRST. Empty endpoints = selector vs pod labels; present
  endpoints but timeouts = targetPort vs containerPort.
- Faults stack: re-run the failing curl after EVERY fix instead of
  assuming one find was the whole story.
- The selector bends to the pods, never the reverse, when the
  workload is declared healthy or off-limits.
- `--show-labels` next to the service selector is the fastest diff;
  one-letter label typos (webb vs web) are a favorite exam fault.
- targetPort is where traffic lands IN the pod; port is only the
  service's own listening port. Mixing them up is the classic
  timeout generator.
