# Q5: CronJob with operational guardrails

**Domain:** Workloads & Scheduling | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/) | [Running Automated Tasks with a CronJob](https://kubernetes.io/docs/tasks/job/automated-tasks-with-cron-jobs/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Create a CronJob `snapshotter` in Namespace `project-cron`:

1. Image `busybox:1.36`, command
   `sh -c "date; echo snapshot taken"`, schedule: every 10 minutes
2. Guardrails: keep at most 2 successful and 1 failed Jobs in
   history; never run two Jobs concurrently
   (`concurrencyPolicy: Forbid`); kill a run that takes longer than
   60 seconds (`activeDeadlineSeconds` on the Job template);
   restartPolicy Never
3. The team needs one snapshot NOW: trigger the CronJob manually as
   a Job named `snapshotter-manual` and wait for it to complete
4. Afterwards pause the CronJob so no scheduled runs happen during
   tonight's maintenance

## Acceptance criteria

- [ ] CronJob spec: schedule, history limits, Forbid, activeDeadlineSeconds 60, restartPolicy Never
- [ ] Job `snapshotter-manual` created FROM the CronJob and completed
- [ ] CronJob suspended

## Hints

<details><summary>Hint 1: generate, then add guardrails</summary>
`k -n project-cron create cronjob snapshotter --image=busybox:1.36
--schedule="*/10 * * * *" --dry-run=client -o yaml -- sh -c "date; echo snapshot taken"`
then add successfulJobsHistoryLimit, failedJobsHistoryLimit,
concurrencyPolicy under spec, and activeDeadlineSeconds under
spec.jobTemplate.spec.
</details>

<details><summary>Hint 2: manual trigger and pause</summary>
`k -n project-cron create job snapshotter-manual --from=cronjob/snapshotter`
(works even when suspended). Pause:
`k -n project-cron patch cronjob snapshotter -p '{"spec":{"suspend":true}}'`.
</details>
