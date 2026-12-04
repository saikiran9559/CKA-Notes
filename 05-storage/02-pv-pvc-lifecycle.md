# PV and PVC: binding, access modes, reclaim

When it shows up: "create a PV of 2Gi backed by hostPath, then a PVC
that binds it, then a pod that uses it", or a troubleshooting task
where a PVC sits Pending. No imperative command exists for either
object; copy the YAML from the docs task page: search "configure
persistent volume storage"
(`/docs/tasks/configure-pod-container/configure-persistent-volume-storage/`)
has pv.yaml, pvc.yaml, and the pod all copyable.

Scope difference graders test: **PV is cluster-scoped, PVC is
namespaced.** The pod and its PVC must share a namespace.

## The pair

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-data
spec:
  capacity:
    storage: 2Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual          # a free-form string on static PVs
  hostPath:
    path: /mnt/data
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: pvc-data
  namespace: default
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual          # must MATCH the PV's string
  resources:
    requests:
      storage: 1Gi                  # PV >= this binds
```

## Binding rules (why a PVC stays Pending)

A PVC binds a PV only when ALL match:

- `storageClassName` equal (see the empty-string trap below)
- PV capacity >= PVC request (a 1Gi claim happily binds a 2Gi PV,
  and gets the WHOLE PV; PVs are not sliced)
- access modes: PV must offer every mode the PVC asks
- optional `spec.volumeName` on the PVC pins an exact PV;
  `selector.matchLabels` filters by PV labels

Empty-string trap: a PV with NO storageClassName can only be
claimed by a PVC that sets `storageClassName: ""` explicitly. A PVC
with the field OMITTED gets the cluster's DEFAULT StorageClass
filled in instead, waits for dynamic provisioning, and never binds
your static PV. When a lab's PVC sits Pending next to a perfectly
good PV, this mismatch is the first thing to check:
`k get pv,pvc` and compare the STORAGECLASS columns.

## Access modes (node-level, not pod-level)

| Mode | Short | Meaning |
|---|---|---|
| ReadWriteOnce | RWO | one NODE mounts read-write; several pods on that node still share it |
| ReadOnlyMany | ROX | many nodes, read-only |
| ReadWriteMany | RWX | many nodes read-write (NFS-style; most cloud block disks cannot) |
| ReadWriteOncePod | RWOP | exactly ONE POD in the whole cluster |

RWO vs RWOP is the quiz favorite: RWO restricts per node, RWOP per
pod.

## Lifecycle states and reclaim

`k get pv` STATUS column: Available -> Bound -> Released (claim
deleted, data still there) -> depends on policy:

- `Retain`: PV stays Released and is NOT reusable; a new PVC will
  not bind it until an admin deletes the PV (data survives on disk)
  or clears `spec.claimRef`. "Why won't my new PVC bind the old
  PV" = this.
- `Delete`: PV and backing storage removed with the claim; the
  default that dynamic provisioners set.
- `Recycle`: deprecated, ignore.

Statically created PVs default to Retain; dynamically provisioned
ones default to Delete (from the StorageClass `reclaimPolicy`).
