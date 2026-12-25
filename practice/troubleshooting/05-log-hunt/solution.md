# Scenario 05 walkthrough: log hunt

`solution.sh` runs the fix end to end; this file explains each step
and WHY each flag is the one that gets the answer.

## The mental model first

`kubectl logs` only shows a container's stdout/stderr, and by
default only the CURRENT container's. In a crash loop the current
container is usually seconds old or not running at all, so its logs
are empty; the story lives in the PREVIOUS attempt, which `-p`
retrieves. The other everyday move is treating logs as plain text:
pipe to grep, redirect to files, and let the RESTARTS column of
`kubectl get po` point you at the pod worth reading. This scenario
is three small reps of exactly those moves.

## Step 1: save the ERROR lines from app-logger

```bash
kubectl logs app-logger -n loghunt | grep ERROR > /root/errors.txt
wc -l /root/errors.txt
```

Expected: a non-zero line count, and every line in the file
contains ERROR. kubectl has no built-in log filtering; grep IS the
filter, and the redirect writes exactly what the grader wants:
only ERROR lines, nothing else. The pod has finished writing, so no
`-f` and no waiting. The `wc -l` is a two-second sanity check that
the grep matched anything at all.

## Step 2: find the crash-looper by the RESTARTS column

```bash
kubectl get po -n loghunt
```

Expected:

```
web-1   1/1   Running            0
web-2   0/1   CrashLoopBackOff   5
web-3   1/1   Running            0
```

The RESTARTS column is the tell: web-2 has a climbing count and
CrashLoopBackOff status while its neighbors sit at 0. No logs
needed yet; the pod list alone answers "which one is broken".

## Step 3: write the name

```bash
echo "web-2" > /root/broken.txt
```

Exactly the bare pod name on a single line, matching the dictated
format (`web-9` style). The answer came off the pod list you just
read, so echoing it is mechanical, not guessing.

## Step 4: find WHY it dies (the actual skill)

```bash
kubectl logs web-2 -n loghunt -p
kubectl describe po web-2 -n loghunt | grep -A4 "Last State"
```

Expected from the logs:

```
FATAL: config /etc/web/app.conf missing
```

and from describe: `Last State: Terminated, Exit Code: 1`. The `-p`
flag is the whole lesson: it shows the PREVIOUS (crashed)
container's output, while plain `kubectl logs` on a crash-looper
often returns nothing because the current attempt just started or
is in backoff. The describe output pairs the message with the exit
code, giving you both the WHAT (exit 1) and the WHY (missing
config). Nothing is submitted for this step, but on the exam this
pairing is how every CrashLoopBackOff diagnosis starts.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: both file checks green: errors.txt holds every ERROR
line and only those, broken.txt holds exactly `web-2`.

## What to remember for the exam

- `kubectl logs <pod> -p` reads the PREVIOUS container's output;
  it is the first command for any CrashLoopBackOff, because the
  current container's logs are usually empty.
- kubectl does not filter logs; `| grep PATTERN > file` is the
  idiom for "save matching lines".
- The RESTARTS column of `kubectl get po` finds the broken pod
  faster than reading anyone's logs.
- Pair `logs -p` with `describe` (Last State, Exit Code) to report
  both the message and the code; questions often ask for the
  reason, not just the name.
- Answer files are graded byte-for-byte: bare names, single line,
  no headers or extra output.
