# Q12: Save the data before decommissioning the claim

**Domain:** Storage | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Persistent Volumes (Reclaiming)](https://kubernetes.io/docs/concepts/storage/persistent-volumes/#reclaiming) | [Change the Reclaim Policy of a PersistentVolume](https://kubernetes.io/docs/tasks/administer-cluster/change-pv-reclaim-policy/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup installs the local-path provisioner, it needs internet.)

## Task

Namespace `project-archive` runs Pod `writer` with PVC
`archive-pvc` (dynamically provisioned, StorageClass `local-path`).
The app is being decommissioned TODAY, but auditors need the data
kept on disk.

Dynamically provisioned PVs inherit `Delete` as reclaimPolicy:
deleting the PVC would destroy the volume. Prevent that:

1. Find the PV bound to `archive-pvc` and patch ITS reclaimPolicy
   to `Retain` (do this FIRST)
2. Delete Pod `writer` and then PVC `archive-pvc`
3. The PV must survive in status `Released` with the data intact
4. Write the PV's name and its hostPath into
   `/opt/course/12/retained.txt` (two lines: `pv: <name>` and
   `path: <hostPath>`)

## Acceptance criteria

- [ ] The PV still exists: reclaimPolicy Retain, status Released
- [ ] The data file is still on the node's disk
- [ ] `retained.txt` holds the PV name and path

## Hints

<details><summary>Hint 1: finding and patching the PV</summary>
`k -n project-archive get pvc archive-pvc` shows the VOLUME name.
`k patch pv <name> -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'`.
Order matters: patch BEFORE deleting the PVC; with Delete still
set, the moment the claim goes, the provisioner wipes the volume.
</details>

<details><summary>Hint 2: where the data physically is</summary>
`k get pv <name> -o jsonpath='{.spec.hostPath.path}'` (local-path
provisions hostPath volumes under /opt/local-path-provisioner/...).
Released means: object kept, claim reference still recorded, not
reusable until an admin clears claimRef; exactly what auditors want.
</details>
