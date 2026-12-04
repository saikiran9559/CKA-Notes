# StorageClasses and dynamic provisioning

When it shows up: "create a StorageClass with X and make it the
default", "why is this PVC Pending" (volumeBindingMode), or as the
invisible actor behind every cloud PVC. Docs: search "storage
classes".

## What it is

A StorageClass is a recipe: WHICH driver creates volumes and HOW.
With one in place, nobody writes PVs by hand anymore: PVC appears,
the provisioner creates a matching PV automatically, they bind.
Static PV questions ([02-pv-pvc-lifecycle.md](02-pv-pvc-lifecycle.md))
exist mostly because exams love the manual path.

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast
provisioner: rancher.io/local-path      # the CSI driver / provisioner
reclaimPolicy: Delete                   # default; Retain to keep data
volumeBindingMode: WaitForFirstConsumer # or Immediate (default)
allowVolumeExpansion: true              # needed later for resize
# parameters: {type: gp3}               # driver-specific knobs
```

StorageClasses are cluster-scoped and mostly immutable; changing
the provisioner or binding mode means recreate.

## volumeBindingMode, the Pending that is NOT a bug

- `Immediate`: provision/bind as soon as the PVC exists.
- `WaitForFirstConsumer`: the PVC stays **Pending ON PURPOSE until
  a pod uses it**, so the volume lands in the same zone/node the
  scheduler picks. `k describe pvc` shows
  `waiting for first consumer to be created before binding`.

That describe message is the answer to a whole category of "broken"
PVC questions: it is not broken, deploy the pod. The KillerCoda /
killer.sh default class (local-path) uses WaitForFirstConsumer, so
you WILL see this during practice.

## The default StorageClass

A PVC that omits `storageClassName` gets the default class. The
default is marked by an annotation, visible as `(default)` in
`k get sc`:

```sh
k get sc
k patch sc <name> -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
# and "false" on the old default; two defaults = NEITHER is used (newest wins in recent versions, do not rely on it)
```

"Make this class the default" tasks = that one patch (or edit the
annotation in YAML). Remember the flip side from the PV note: a PVC
that wants a STATIC unclassed PV must say `storageClassName: ""` to
opt OUT of the default.

## Provisioner oddities

- `kubernetes.io/no-provisioner`: a class for local/static volumes
  that CANNOT provision dynamically; used to group local PVs with
  WaitForFirstConsumer.
- A PVC naming a class whose provisioner does not exist in the
  cluster waits Pending forever with provisioning errors in
  `k describe pvc` events; the fix is naming a class that exists
  (`k get sc` first, always).

## CSI in one paragraph

The provisioner named in the class is a CSI driver: the plugin
interface through which Kubernetes asks external storage for
volumes (the storage sibling of CNI for networking and CRI for
runtimes). For the exam: know the acronym mapping and that drivers
install as pods (`k get po -n kube-system | grep -i csi` or a
vendor namespace); you will not write CSI objects.
