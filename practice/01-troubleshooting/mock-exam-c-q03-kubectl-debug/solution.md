# Q3 walkthrough: no shell, no exec, use an ephemeral container

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

`kubectl debug` on a pod adds an EPHEMERAL CONTAINER to the live
pod: no restart, no recreation, same UID. That is the whole point
when the image is shell-less and security forbids touching the pod.
The one flag that matters is `--target=app`: it puts the debugger
into the TARGET container's process namespace, so `/proc/1` inside
the debugger IS the app's PID 1. Without `--target`, PID 1 would be
the debugger's own shell and your answer would be wrong. Limits
worth knowing: ephemeral containers cannot be removed again and have
no ports or probes; they are for inspection only.

## Step 1: confirm exec really is impossible

```bash
kubectl -n project-shield exec secure-app -- sh
```

Expected: an exec error because the image contains no shell and no
binaries at all. You cannot get INTO the container, so you bring
your own container alongside it.

## Step 2: attach the debugger and run the command

```bash
kubectl -n project-shield debug secure-app \
  --image=busybox:1.36 --container=debugger --target=app \
  -- cat /proc/1/comm
```

Expected: the command returns (the attach may print little or
nothing itself; the output lands in the ephemeral container's logs).
What each dictated flag does:

- `--image=busybox:1.36`: the toolbox you bring; busybox has `cat`.
- `--container=debugger`: the required name for the ephemeral
  container; the grader checks it in the pod status.
- `--target=app`: share the `app` container's process namespace, so
  /proc/1 belongs to the app, not to busybox.
- `-- cat /proc/1/comm`: non-interactive variant; the answer is one
  word, so run the command and read it from logs instead of typing
  inside an interactive shell.

## Step 3: read the answer from the debugger's logs

Attach is asynchronous, so give the ephemeral container a moment to
finish before reading:

```bash
sleep 5
kubectl -n project-shield logs secure-app -c debugger | tr -d '[:space:]' \
  > /opt/course/3/pid1.txt
cat /opt/course/3/pid1.txt; echo
```

Expected: the binary name of the app's PID 1 (one word). The
`tr -d '[:space:]'` strips the trailing newline so the file holds
exactly the name; `-c debugger` selects the ephemeral container's
log stream within the pod.

## Step 4: confirm the pod was never touched

```bash
kubectl -n project-shield get pod secure-app \
  -o jsonpath='{.status.ephemeralContainerStatuses[*].name}{"\n"}'
```

Expected: `debugger`. The ephemeral container is visible in the pod
STATUS, which proves two things at once: the debug container was
attached with the right name, and the pod object is the original one
(same UID, still Running) because ephemeral containers never restart
a pod.

## Step 5: prove it

```bash
cat /opt/course/3/pid1.txt
kubectl -n project-shield get pod secure-app   # Running, original pod
bash lab.sh verify
```

## What to remember for the exam

- Shell-less image + "do not recreate" = `kubectl debug` with an
  ephemeral container; exec and `debug --copy-to` are both wrong
  here (copy-to makes a NEW pod).
- `--target=<container>` is the trap: without it /proc/1 is your own
  debug shell, and the shared process namespace is the entire reason
  the technique works.
- Non-interactive pattern: `debug ... -- <cmd>`, then
  `kubectl logs <pod> -c <debug-container>` to harvest the output.
- Ephemeral containers appear under
  `.status.ephemeralContainerStatuses`, cannot be removed, and have
  no ports or probes.
- Answer files want exact content: strip whitespace when the grader
  compares a single word.
