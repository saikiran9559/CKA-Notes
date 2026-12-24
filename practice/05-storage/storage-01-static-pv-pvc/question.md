# Scenario 01: Static PV, PVC, and a pod (the full chain)

**Domain:** Storage | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

1. Create a PersistentVolume named `app-pv`:
   - capacity `1Gi`, access mode `ReadWriteOnce`
   - `storageClassName: manual`, reclaim policy `Retain`
   - backed by `hostPath` at `/mnt/app-data`
2. Create a PersistentVolumeClaim named `app-pvc` in namespace
   `storage-task` requesting `500Mi` so that it binds `app-pv`.
3. Create a pod named `web` in namespace `storage-task`, image
   `nginx:1.27`, mounting the claim at `/usr/share/nginx/html`.
4. Write a file into the volume THROUGH the pod:
   `k exec web -n storage-task -- sh -c 'echo persistent > /usr/share/nginx/html/index.html'`

## Acceptance criteria

- [ ] `app-pv` exists with the exact capacity/mode/class/policy above
- [ ] `app-pvc` is Bound to `app-pv` (not to a dynamically made PV!)
- [ ] pod `web` is Running with the claim mounted at the right path
- [ ] `/mnt/app-data/index.html` exists on the node WHERE THE POD
      RUNS (hostPath is per-node; on a 2-node playground that is the
      worker, not controlplane)

## Hints

<details><summary>Hint 1: where to get the YAML</summary>
No imperative command exists for PV/PVC. Docs search: "configure
persistent volume storage"; the task page has pv.yaml, pvc.yaml and
the pod, adjust names/sizes.
</details>

<details><summary>Hint 2: PVC binds a dynamic PV instead of app-pv</summary>
Your PVC omitted storageClassName, so the DEFAULT class provisioned
a fresh PV. Set `storageClassName: manual` in the claim to match
app-pv. Delete and recreate the PVC (most PVC fields are immutable).
</details>
