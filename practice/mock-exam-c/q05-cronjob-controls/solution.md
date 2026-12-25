# Q5 walkthrough: CronJob with operational guardrails

`solution.sh` runs the fix end to end; this file explains each step
and WHY each field sits where it does.

## The mental model first

A CronJob is three specs nested inside each other, and every guardrail
in this task belongs to exactly one level:

1. CRONJOB level (`spec`): anything about scheduling and history:
   `schedule`, `concurrencyPolicy`, `successfulJobsHistoryLimit`,
   `failedJobsHistoryLimit`, `suspend`.
2. JOB level (`spec.jobTemplate.spec`): anything about one run as a
   whole: `activeDeadlineSeconds`, `backoffLimit`, `completions`.
3. POD level (`spec.jobTemplate.spec.template.spec`): anything about
   the container: `restartPolicy`, image, command.

Putting a field one level too high or too low is the classic way to
lose these points. Also: `create job --from=cronjob/...` copies the
jobTemplate verbatim and works even while the CronJob is suspended,
so the manual trigger and the pause can happen in either order.

## Step 1: write the CronJob with every field at its level

```bash
kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: CronJob
metadata:
  name: snapshotter
  namespace: project-cron
spec:
  schedule: "*/10 * * * *"
  concurrencyPolicy: Forbid
  successfulJobsHistoryLimit: 2
  failedJobsHistoryLimit: 1
  jobTemplate:
    spec:
      activeDeadlineSeconds: 60
      template:
        spec:
          restartPolicy: Never
          containers:
          - name: snapshotter
            image: busybox:1.36
            command: ["sh", "-c", "date; echo snapshot taken"]
EOF
```

Reasoning per dictated field:

- `schedule: "*/10 * * * *"`: "every 10 minutes" in cron syntax.
  Always quote it; `*` unquoted can trip YAML parsing.
- `concurrencyPolicy: Forbid`: CronJob level. Skips a new run while
  the previous Job is still active (the other values are `Allow` and
  `Replace`).
- `successfulJobsHistoryLimit: 2` / `failedJobsHistoryLimit: 1`:
  CronJob level; how many finished Jobs the controller keeps around.
- `activeDeadlineSeconds: 60`: JOB level, under `jobTemplate.spec`.
  Kills the whole run after 60s. Putting it on the pod spec also
  exists but means something different; the task says "on the Job
  template".
- `restartPolicy: Never`: POD level. Jobs only allow `Never` or
  `OnFailure`; the default `Always` is rejected.

A faster start on the exam: generate the skeleton with
`kubectl -n project-cron create cronjob snapshotter --image=busybox:1.36
--schedule="*/10 * * * *" --dry-run=client -o yaml -- sh -c "date; echo snapshot taken"`
and then add the four guardrail fields by hand.

## Step 2: trigger one run manually

```bash
kubectl -n project-cron create job snapshotter-manual --from=cronjob/snapshotter
kubectl -n project-cron wait --for=condition=complete job/snapshotter-manual --timeout=120s
```

Expected: `job.batch/snapshotter-manual created`, then the wait
returns once the condition is met. `--from=cronjob/snapshotter`
stamps out a Job from the CronJob's jobTemplate, so the manual run
inherits the deadline and restartPolicy automatically. Do NOT write
the Job by hand; the grader checks it was created FROM the CronJob
template (same spec).

## Step 3: pause the CronJob

```bash
kubectl -n project-cron patch cronjob snapshotter -p '{"spec":{"suspend":true}}'
```

Expected: `cronjob.batch/snapshotter patched`. `suspend: true` stops
the controller from creating NEW scheduled Jobs; it does not touch
Jobs already running, and manual `--from` creation still works.

## Step 4: eyeball the result

```bash
kubectl -n project-cron get cronjob,job
```

Expected: CronJob `snapshotter` shows `SUSPEND: True`, and Job
`snapshotter-manual` shows `COMPLETIONS: 1/1`. Scheduled runs will
not appear tonight.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: spec fields, completed manual Job, suspended
CronJob.

## What to remember for the exam

- Field placement map: concurrency/history/suspend at CronJob
  `spec`, `activeDeadlineSeconds` at `jobTemplate.spec`,
  `restartPolicy` at the pod spec. Recite it before typing.
- `kubectl create job NAME --from=cronjob/NAME` is the only sane way
  to "run a CronJob now", and it works while suspended.
- Pause with a one-line patch:
  `kubectl patch cronjob X -p '{"spec":{"suspend":true}}'`.
- Jobs require `restartPolicy: Never` or `OnFailure`; forgetting this
  is a silent generator trap when adapting Deployment YAML.
- Quote the cron schedule string in YAML.
