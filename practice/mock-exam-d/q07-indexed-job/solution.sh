#!/usr/bin/env bash
# Q7 solution.
# Field placement recap (same trap family as CronJobs):
#   completions/parallelism/completionMode/backoffLimit/ttl -> JOB spec
#   restartPolicy -> POD template (Jobs need Never or OnFailure)
# Indexed mode: the control plane numbers completions 0..5; each pod
# sees its number as $JOB_COMPLETION_INDEX and carries it as the
# label/annotation batch.kubernetes.io/job-completion-index, which
# makes "find the pod for chunk 4" a one-line selector.
set -euo pipefail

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

kubectl -n project-batch wait --for=condition=complete job/chunk-processor --timeout=180s

P4=$(kubectl -n project-batch get pods \
  -l batch.kubernetes.io/job-completion-index=4 \
  -o jsonpath='{.items[0].metadata.name}')
kubectl -n project-batch logs "$P4" | tee /opt/course/7/chunk4.txt

kubectl -n project-batch get job,pods
echo "done; run: bash lab.sh verify"
