# Q7 walkthrough: parallel Indexed Job

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A NonIndexed Job runs N identical pods; none of them knows which
piece of work it owns. `completionMode: Indexed` makes the control
plane number the completions 0..completions-1, and every pod learns
its number through the env var `JOB_COMPLETION_INDEX` and the
label/annotation `batch.kubernetes.io/job-completion-index`. That is
exactly the shape of "split a dataset into 6 chunks, each pod owns
one chunk". The second thing this task drills is field placement:
`completions`, `parallelism`, `completionMode`, `backoffLimit`, and
`ttlSecondsAfterFinished` all live on the JOB spec, while
`restartPolicy` lives on the POD template (and must be `Never` or
`OnFailure`, since Jobs reject the default `Always`).

## Step 1: write the Job with every dictated field

```bash
kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: Job
metadata:
  name: chunk-processor
  namespace: project-batch
spec:
  completions: 6
  parallelism: 2
  completionMode: Indexed
  backoffLimit: 3
  ttlSecondsAfterFinished: 3600
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: worker
        image: busybox:1.36
        command: ["sh", "-c", "echo \"processing chunk $JOB_COMPLETION_INDEX\"; sleep 3"]
EOF
```

Field by field:

- `completions: 6` / `parallelism: 2`: 6 chunks total, at most 2
  pods running at once (so three waves of two).
- `completionMode: Indexed`: without it there is no
  `JOB_COMPLETION_INDEX` and every pod prints the same thing.
- `backoffLimit: 3` and `ttlSecondsAfterFinished: 3600` are dictated;
  the TTL deletes the finished Job (and its pods) after one hour.
- `restartPolicy: Never` sits in the pod template, not the Job spec.
- The command uses `sh -c` so `$JOB_COMPLETION_INDEX` is expanded by
  the shell inside the container, at runtime, where the env var
  exists. Single quotes around the heredoc delimiter keep YOUR shell
  from eating the `$` while you paste.

## Step 2: wait for all 6 completions

```bash
kubectl -n project-batch wait --for=condition=complete job/chunk-processor --timeout=180s
```

Expected: `job.batch/chunk-processor condition met` after roughly
three waves of `sleep 3` plus image pulls. The Job is only complete
when all 6 indexed slots have succeeded; waiting here guarantees the
chunk-4 pod exists and has finished before you go hunting for it.

## Step 3: find chunk 4's pod by its index label

```bash
P4=$(kubectl -n project-batch get pods \
  -l batch.kubernetes.io/job-completion-index=4 \
  -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-batch logs "$P4" | tee /opt/course/7/chunk4.txt
```

Expected output (and file content): `processing chunk 4`. This is
why Indexed mode matters: the index is a LABEL on each pod, so "the
pod that processed chunk 4" is a one-line selector instead of
grepping six logs. Completed pods stick around until the TTL fires,
so the logs are still readable.

## Step 4: sanity check the result

```bash
kubectl -n project-batch get job,pods
```

Expected: the Job shows `6/6` completions and six pods in
`Completed` state (names end in `-0` through `-5` in Indexed mode).

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: Job spec fields, 6 succeeded completions, and
`chunk4.txt` holding `processing chunk 4`.

## What to remember for the exam

- Field placement: completions, parallelism, completionMode,
  backoffLimit, ttlSecondsAfterFinished are JOB spec;
  restartPolicy (Never or OnFailure) is POD template. Same trap
  family as CronJob vs its jobTemplate.
- "Each pod must know which piece it owns" = `completionMode:
  Indexed`; the pod reads `JOB_COMPLETION_INDEX` (0-based).
- Find an indexed pod with
  `-l batch.kubernetes.io/job-completion-index=<n>`; no log grepping.
- Env vars in a pod command need `sh -c '... $VAR ...'`; a plain
  `command: ["echo", "$VAR"]` prints the literal string.
- `ttlSecondsAfterFinished` deletes the Job AND its pods later; grab
  any logs you need before the TTL, or set it generously.
