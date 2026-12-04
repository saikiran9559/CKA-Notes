# Q12: Migrate data between two PersistentVolumes

**Domain:** Storage | **Weight:** 6% | **Time:** ~12 min
**Quick Reference:** [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/) | [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The old storage of Project Disk is being retired. PV `old-data-pv`
(hostPath `/opt/data-old`, StorageClass name `old-data`) is bound
by PVC `old-data-pvc` in Namespace `project-disk` and contains
data.

1. Create the replacement: PV `new-data-pv`, 2Gi, ReadWriteOnce,
   hostPath `/opt/data-new`, storageClassName `new-data`; and PVC
   `new-data-pvc` in `project-disk` (2Gi, RWO, storageClassName
   `new-data`), Bound
2. Create a Job `migrate-data` in `project-disk` (image
   `busybox:1.36`) that mounts BOTH claims and copies ALL files
   from the old volume to the new one (e.g.
   `cp -a /old/. /new/`), then completes
3. The original data must remain on the old volume (copy, not move)

## Acceptance criteria

- [ ] new PV/PVC exist with the dictated specs and are Bound
- [ ] Job completed with both PVCs mounted
- [ ] The planted file exists with identical content on the NEW volume
- [ ] It still exists on the OLD volume

## Hints

<details><summary>Hint 1: one Pod, two claims</summary>
A Pod can mount any number of PVCs: two entries in `volumes` (each
with its persistentVolumeClaim) and two `volumeMounts` (e.g. /old
read-only, /new read-write). RWO is no obstacle: both volumes are
used by the SAME pod.
</details>

<details><summary>Hint 2: Job shape</summary>
`restartPolicy: Never`, command
`sh -c "cp -a /old/. /new/ && ls -l /new"`. If the Job pod stays
Pending, describe it: a PVC typo in `claimName` is the usual cause.
</details>
