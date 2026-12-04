# Using PVCs in pods, and expanding volumes

When it shows up: the standard storage exam task is the full chain
in one question: PV (or SC) -> PVC -> pod mounting it -> prove a
file persists. Plus "grow this volume to 2Gi".

## Wiring a claim into a pod

```yaml
spec:
  containers:
  - name: app
    image: nginx
    volumeMounts:
    - name: data                 # matches volumes.name below
      mountPath: /usr/share/nginx/html
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: pvc-data        # the PVC, same namespace as the pod
```

Build order under time pressure: `k run`/`k create deploy` with
`$do` for the skeleton, paste the volumes/volumeMounts pair, apply.
The docs task page (search "configure persistent volume storage")
has this exact trio copyable.

Verify the chain end to end, not just Running:

```sh
k get pv,pvc                      # both Bound
k describe po <pod> | grep -A3 Volumes
k exec <pod> -- sh -c 'echo hi > /usr/share/nginx/html/t; cat /usr/share/nginx/html/t'
```

## Troubleshooting the chain

- Pod Pending, event `pod has unbound immediate PersistentVolumeClaims`:
  the PVC is not Bound; go diagnose the PVC, not the pod.
- PVC Pending: `k describe pvc` events tell you which case:
  "waiting for first consumer" = fine, deploy the pod
  ([03-storageclasses-dynamic.md](03-storageclasses-dynamic.md));
  no matching PV / class mismatch = binding rules in
  [02-pv-pvc-lifecycle.md](02-pv-pvc-lifecycle.md); provisioning
  errors = the class or driver.
- Pod Running but writes vanish on reschedule: the volume was
  hostPath/emptyDir, not the claim; check what actually got mounted.
- Deleting a PVC still used by a pod just hangs (finalizer
  `kubernetes.io/pvc-protection`, Terminating forever): delete the
  pod first. Same protection idea on bound PVs.

## Expanding a volume

Only grow, never shrink, and only if the StorageClass says
`allowVolumeExpansion: true`:

```sh
k edit pvc pvc-data        # raise spec.resources.requests.storage
k get pvc                  # CAPACITY updates; may need the pod
                           # restarted/attached depending on driver,
                           # watch events for FileSystemResizePending
```

Editing the PV's capacity directly is the wrong answer; the PVC is
the resize interface. If edit is rejected, check the class for the
missing allowVolumeExpansion flag first.

## StatefulSet footnote

`volumeClaimTemplates` in a StatefulSet stamp one PVC per replica
(`<template>-<sts>-<ordinal>`); deleting the StatefulSet leaves the
PVCs behind by design. Recognize the name pattern when a question
asks where a replica's data lives.
