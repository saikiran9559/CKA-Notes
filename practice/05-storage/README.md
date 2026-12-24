# Storage (10%)

Copies of every practice question in this CKA domain, gathered from the
topic folders, retake drills, and mock exams under `practice/`. The
originals stay where they were; the mock exam `grade.sh` scripts still
grade the originals, not these copies.

Each folder is self-contained: `bash lab.sh setup`, solve it, then
`bash lab.sh verify` and `bash lab.sh cleanup`.

| Question | Title | Source |
|---|---|---|
| [mock-exam-a-q04-pv-pvc-deployment](mock-exam-a-q04-pv-pvc-deployment/question.md) | Q4: PV, PVC and a Deployment that mounts it | `../mock-exam-a/q04-pv-pvc-deployment` |
| [mock-exam-a-q05-storageclass-job-backup](mock-exam-a-q05-storageclass-job-backup/question.md) | Q5: StorageClass and a Job with a dynamically provisioned PVC | `../mock-exam-a/q05-storageclass-job-backup` |
| [mock-exam-b-q12-ephemeral-volume](mock-exam-b-q12-ephemeral-volume/question.md) | Q12: Generic ephemeral volume for a scratch workload | `../mock-exam-b/q12-ephemeral-volume` |
| [mock-exam-c-q12-storage-migration-job](mock-exam-c-q12-storage-migration-job/question.md) | Q12: Migrate data between two PersistentVolumes | `../mock-exam-c/q12-storage-migration-job` |
| [mock-exam-d-q12-pv-retain-released](mock-exam-d-q12-pv-retain-released/question.md) | Q12: Save the data before decommissioning the claim | `../mock-exam-d/q12-pv-retain-released` |
| [storage-01-static-pv-pvc](storage-01-static-pv-pvc/question.md) | Scenario 01: Static PV, PVC, and a pod (the full chain) | `../storage/01-static-pv-pvc` |
| [storage-02-pvc-pending-fix](storage-02-pvc-pending-fix/question.md) | Scenario 02: Fix the Pending PVC (binding rules) | `../storage/02-pvc-pending-fix` |
| [storage-03-default-storageclass](storage-03-default-storageclass/question.md) | Scenario 03: New StorageClass, switch the default | `../storage/03-default-storageclass` |
| [storage-04-shared-volume-sidecar](storage-04-shared-volume-sidecar/question.md) | Scenario 04: emptyDir shared between containers | `../storage/04-shared-volume-sidecar` |
| [storage-05-released-pv-rebind](storage-05-released-pv-rebind/question.md) | Scenario 05: Rebind a Released PV (Retain aftermath) | `../storage/05-released-pv-rebind` |
| [storage-06-local-pv-nodeaffinity](storage-06-local-pv-nodeaffinity/question.md) | Scenario 06: local PV with nodeAffinity (data lives on ONE node) | `../storage/06-local-pv-nodeaffinity` |
