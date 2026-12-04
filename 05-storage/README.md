# Storage (10%)

One file per topic in this folder; the checklist below links to a
topic's notes once they exist. The standard exam task chains all
four files: class or PV -> PVC -> pod mount -> verify.

## Checklist

- [ ] Volume types, emptyDir vs hostPath, mounts:
  [01-volume-types.md](01-volume-types.md)
- [ ] PersistentVolumes and PersistentVolumeClaims: binding rules,
  access modes, reclaim policies:
  [02-pv-pvc-lifecycle.md](02-pv-pvc-lifecycle.md)
- [ ] StorageClasses, dynamic provisioning, default class,
  WaitForFirstConsumer: [03-storageclasses-dynamic.md](03-storageclasses-dynamic.md)
- [ ] Using PVCs in pods; expanding volumes; troubleshooting the
  chain: [04-using-pvcs-in-pods.md](04-using-pvcs-in-pods.md)
