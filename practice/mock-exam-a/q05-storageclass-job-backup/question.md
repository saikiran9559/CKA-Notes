# Q5: StorageClass and a Job with a dynamically provisioned PVC

**Domain:** Storage | **Weight:** 6% | **Time:** ~12 min
**Quick Reference:** [Storage Classes](https://kubernetes.io/docs/concepts/storage/storage-classes/) | [Dynamic Volume Provisioning](https://kubernetes.io/docs/concepts/storage/dynamic-provisioning/) | [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup installs the local-path provisioner, it needs internet.)

## Task

There is a backup Job which needs to be adjusted to use a PVC to store
backups.

1. Create a StorageClass named `local-backup` which uses
   `provisioner: rancher.io/local-path` and
   `volumeBindingMode: WaitForFirstConsumer`. To prevent possible
   data loss the StorageClass should keep a PV retained even if a
   bound PVC is deleted.
2. Adjust the Job at `/opt/course/5/backup.yaml` so it stores the
   backup in a PVC named `backup-pvc` (Namespace `project-bern`)
   which requests 50Mi storage and uses the new StorageClass. The PV
   should be created automatically by the provisioner, NOT manually.
3. Deploy your changes and verify the Job completed once and the PVC
   is bound to a newly created PV.

To re-run a Job, delete it and create it again.

## Acceptance criteria

- [ ] SC `local-backup`: provisioner rancher.io/local-path, WaitForFirstConsumer, reclaimPolicy Retain
- [ ] PVC `backup-pvc` in `project-bern`: 50Mi, class local-backup, Bound
- [ ] The bound PV was dynamically provisioned and has reclaimPolicy Retain
- [ ] Job `backup-runner` completed successfully using the PVC

## Hints

<details><summary>Hint 1: the "keep the PV" wording</summary>
That is `reclaimPolicy: Retain` on the StorageClass. Docs search
"storage class" has an example with provisioner, reclaimPolicy and
volumeBindingMode side by side.
</details>

<details><summary>Hint 2: PVC stays Pending forever?</summary>
WaitForFirstConsumer means the PV is only provisioned once a Pod
using the claim is scheduled. Pending BEFORE the Job runs is normal.
If it stays Pending after, check the Job pod events.
</details>
