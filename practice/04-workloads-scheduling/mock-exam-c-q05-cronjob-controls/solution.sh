#!/usr/bin/env bash
# Q5 solution.
# Field placement is the whole difficulty here:
#   spec.concurrencyPolicy / history limits  -> CRONJOB level
#   spec.jobTemplate.spec.activeDeadlineSeconds -> JOB level
#   spec.jobTemplate.spec.template.spec.restartPolicy -> POD level
# create job --from=cronjob copies the jobTemplate verbatim; it also
# works while the cronjob is suspended, so order of 3 and 4 is free.
set -euo pipefail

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

kubectl -n project-cron create job snapshotter-manual --from=cronjob/snapshotter
kubectl -n project-cron wait --for=condition=complete job/snapshotter-manual --timeout=120s

kubectl -n project-cron patch cronjob snapshotter -p '{"spec":{"suspend":true}}'

kubectl -n project-cron get cronjob,job
echo "done; run: bash lab.sh verify"
