# Q4 walkthrough: add a native sidecar to a Deployment

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A native sidecar (GA since v1.33) is an entry in `initContainers`
with container-level `restartPolicy: Always`, the only restartPolicy
value an init container may carry. That one field changes the
semantics completely: instead of running to completion before the
next container starts, the sidecar starts, STAYS running for the
whole pod lifetime, stops after the main container, and does not
block Job completion. The exam phrase "init container that keeps
running" always means this pattern. A second regular container would
also tail the log, but it loses the start-before/stop-after
guarantees and fails the acceptance criteria here.

## Step 1: look at what exists

```bash
kubectl -n project-mercury get deploy cleaner
kubectl -n project-mercury get pods
kubectl -n project-mercury logs deploy/cleaner
```

Expected: one Running replica and EMPTY logs. The app writes to
`/var/log/cleaner/cleaner.log` inside the emptyDir volume `logs`
instead of stdout, so `kubectl logs` has nothing to show. The sidecar
will share that volume and stream the file to its own stdout.

## Step 2: add the sidecar to the pod template

```bash
kubectl -n project-mercury patch deploy cleaner --type merge -p '
spec:
  template:
    spec:
      initContainers:
      - name: logger
        image: busybox:1.36
        command: ["sh", "-c", "tail -n+1 -f /var/log/cleaner/cleaner.log"]
        restartPolicy: Always
        volumeMounts:
        - name: logs
          mountPath: /var/log/cleaner
'
```

(`kubectl -n project-mercury edit deploy cleaner` and pasting the
same initContainers block works just as well on the exam.)

Each dictated field:

- `initContainers` + `restartPolicy: Always` is the pair that makes
  it a native sidecar; omit the restartPolicy and the pod never
  leaves Init because tail -f never exits.
- `name: logger`, `image: busybox:1.36` and the tail command are
  verbatim from the task. `tail -n+1 -f` prints the file from line 1
  and then follows it.
- `volumeMounts` reuses the EXISTING `logs` volume at
  `/var/log/cleaner`, the same path the app writes to; no new volume
  is added.
- The regular `containers` list is untouched, keeping exactly one
  app container, as the grader requires.

## Step 3: wait for the rollout

```bash
kubectl rollout status -n project-mercury deploy/cleaner --timeout=120s
kubectl -n project-mercury get pods
```

Expected: `deployment "cleaner" successfully rolled out` and a new
pod showing READY 2/2. The sidecar counts toward readiness even
though it sits in initContainers. If the pod hangs in
`Init:0/1`, the restartPolicy line is missing: the kubelet is
waiting for a tail -f to "complete", which it never will.

## Step 4: read the log through the sidecar

```bash
POD=$(kubectl get pod -n project-mercury -l app=cleaner \
  -o jsonpath='{.items[?(@.status.phase=="Running")].metadata.name}' | awk '{print $1}')
kubectl logs -n project-mercury "$POD" -c logger --tail=5
```

Expected: the cleaner application's log lines. `-c logger` targets
the sidecar container; its stdout is the tailed file, so
`kubectl logs` finally shows the app log, which was the point of the
whole task.

## Step 5: prove it

```bash
bash lab.sh verify
```

## What to remember for the exam

- Native sidecar = initContainers entry + `restartPolicy: Always` at
  the CONTAINER level. That is the only restartPolicy allowed on an
  init container, and the only field separating sidecar from
  ordinary init container.
- "Init container that keeps running" in a task means this pattern,
  never a second regular container.
- A sidecar stuck at `Init:0/1` forever = you forgot
  `restartPolicy: Always` and the kubelet waits for it to finish.
- Reuse the pod's existing volumes in the sidecar's volumeMounts;
  log-shipping sidecars work by sharing an emptyDir with the app.
- `kubectl logs <pod> -c <name>` reads any container, init or
  regular; sidecar logs live under the sidecar's name.
