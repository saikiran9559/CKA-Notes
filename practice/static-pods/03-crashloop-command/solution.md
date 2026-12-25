# Scenario 03 walkthrough: static pod visible but crash-looping

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Once a static pod is VISIBLE in kubectl, the whole normal pod
toolkit applies: describe, logs, events. CrashLoopBackOff is not a
cause, it is a consequence: the container starts, exits non-zero,
and the kubelet backs off between retries. The diagnosis is always
"what was the exit code and what did the previous attempt print",
which `describe` (Last State) and `logs -p` answer. The static-pod
twist is only the FIX surface: `kubectl edit` is refused or
reverted on mirror pods, because the kubelet owns them; the
manifest file is the API.

## Step 1: confirm the symptom precisely

```bash
kubectl get po
```

Expected: `worker-static-<node>` in CrashLoopBackOff with a
climbing RESTARTS count. The pod exists, so this is not a
manifest-location or parse problem; something inside the container
is exiting.

## Step 2: read the describe output

```bash
kubectl describe po "worker-static-$(hostname)"
```

Expected, in the container section:

```
Last State:  Terminated
  Exit Code: 2
Command:
  sh -c echo starting worker; exit 2
```

The command line literally ends in `exit 2`, and the Last State
confirms the container terminates with that code. Read the Command
block BEFORE blaming the image or the app; here the command IS the
bug.

## Step 3: confirm with the previous attempt's logs

```bash
kubectl logs "worker-static-$(hostname)" -p
```

Expected: `starting worker`. The `-p` flag shows the PREVIOUS
container's output, which is what you want in a crash loop: the
current container may not exist yet during backoff. The pod ran,
printed its line, and exited exactly as commanded. Nothing deeper
is wrong; the fix is to give it a command that stays alive.

## Step 4: fix the command in the manifest file

```bash
sudo sed -i 's|command: .*|command: ["sh", "-c", "sleep 3600"]|' \
  /etc/kubernetes/manifests/worker-static.yaml
```

Not `kubectl edit`: mirror pods reject or revert edits because the
kubelet re-asserts the file's content. The manifest is the only
writable surface. The replacement command `["sh", "-c",
"sleep 3600"]` keeps the dictated busybox:1.36 image and satisfies
the pod's stated purpose, idling, without changing anything else.

## Step 5: let the kubelet recreate the container

```bash
sleep 10
kubectl get po "worker-static-$(hostname)"
```

Expected: `1/1 Running`, and on repeated gets the RESTARTS count
stops climbing. The kubelet notices the file change and replaces
the container on its own; no restarts of the kubelet, no delete
needed. If the pod was deep in backoff, it can take a few extra
seconds.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: pod Running, no new restarts, image still
busybox:1.36, and you can state the previous exit code (2) because
you read it before fixing.

## What to remember for the exam

- CrashLoopBackOff diagnosis order: `describe` for Exit Code and
  Command, then `logs -p` for the previous attempt's output. Empty
  or trivial logs plus a shell command usually means the command
  itself is the bug.
- `kubectl logs -p` is the crash-loop flag; the current container
  often does not exist during backoff.
- `kubectl edit` does not work on mirror pods; static pods are
  fixed by editing the file in /etc/kubernetes/manifests/.
- The kubelet auto-applies manifest changes within seconds; never
  waste exam time restarting the kubelet for a content change.
- Read the exit code BEFORE fixing; exam questions (and real
  postmortems) ask you to explain what happened, not just make it
  green.
