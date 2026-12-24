# Q4: PV, PVC and a Deployment that mounts it

**Domain:** Storage | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/) | [Configure a Pod to Use a PersistentVolume](https://kubernetes.io/docs/tutorials/configuration/configure-persistent-volume-storage/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Do the following for Project t230:

1. Create a new PersistentVolume named `earth-pv`. It should have a
   capacity of 2Gi, accessMode ReadWriteOnce, hostPath
   `/Volumes/Data` and NO storageClassName defined.
2. Create a new PersistentVolumeClaim in Namespace `project-t230`
   named `earth-pvc`. It should request 2Gi storage, accessMode
   ReadWriteOnce and should NOT define a storageClassName. The PVC
   must bind to the PV correctly.
3. Create a new Deployment `earth-web` in Namespace `project-t230`
   with 2 replicas, image `httpd:2-alpine`, which mounts that volume
   at `/tmp/earth-data`.

## Acceptance criteria

- [ ] PV `earth-pv`: 2Gi, RWO, hostPath /Volumes/Data, no storageClassName
- [ ] PVC `earth-pvc` is Bound to `earth-pv`
- [ ] Deployment `earth-web`: 2 ready replicas, image httpd:2-alpine, claim mounted at /tmp/earth-data

## Hints

<details><summary>Hint 1: where to get the YAML</summary>
Docs search "persistent volume" -> "Configure a Pod to Use a
PersistentVolume for Storage" has copyable PV and PVC examples.
Delete the storageClassName lines from both.
</details>

<details><summary>Hint 2: PVC stays Pending?</summary>
If the cluster has a default StorageClass, a PVC without
storageClassName gets it assigned and will NOT bind your PV. Then
set `storageClassName: ""` explicitly in the PVC. Check with
`k get pvc -n project-t230 -o yaml`.
</details>
