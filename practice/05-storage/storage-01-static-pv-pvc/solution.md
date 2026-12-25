# Scenario 01 walkthrough: static PV, PVC, and a pod

`solution.sh` runs the fix end to end; this file explains each step
and WHY every field in the YAML is the way it is.

## The mental model first

Static provisioning is a three-link chain: a PV describes storage
that exists, a PVC claims a matching PV, and a pod mounts the
claim. Binding is by MATCHING, not by name: the claim's
storageClassName must equal the PV's, the request must fit the
capacity, and access modes must be compatible. The sneaky part on a
cluster with a default StorageClass: a PVC that OMITS
storageClassName gets handed to the default provisioner, which
mints a fresh dynamic PV, and your hand-made PV sits there unbound.
`storageClassName: manual` on both sides is the pairing string that
prevents this.

## Step 1: create the PV

No imperative command exists for PV or PVC; on the exam you copy
the skeleton from the docs page "configure persistent volume
storage" and edit it.

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: app-pv
spec:
  capacity:
    storage: 1Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath:
    path: /mnt/app-data
EOF
```

Every field is dictated by the task: 1Gi capacity, RWO,
`Retain` so a deleted claim does not wipe the data, class `manual`
as the pairing string, and hostPath at `/mnt/app-data`. PVs are
cluster-scoped: no namespace.

## Step 2: create the PVC that will bind it

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: app-pvc
  namespace: storage-task
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  resources:
    requests:
      storage: 500Mi
EOF
```

The load-bearing line is `storageClassName: manual`: omit it and
the DEFAULT class dynamically provisions a fresh PV, the claim
binds that one, and the acceptance check "Bound to app-pv" fails.
500Mi <= 1Gi satisfies the size rule; the claim binds the whole PV
anyway (claims do not slice volumes).

## Step 3: create the pod mounting the claim

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: web
  namespace: storage-task
spec:
  containers:
  - name: web
    image: nginx:1.27
    volumeMounts:
    - name: html
      mountPath: /usr/share/nginx/html
  volumes:
  - name: html
    persistentVolumeClaim:
      claimName: app-pvc
EOF
```

The pod references the CLAIM, never the PV directly: `volumes[]`
declares `persistentVolumeClaim.claimName: app-pvc`, and
`volumeMounts[]` wires that volume name to the dictated path.

## Step 4: wait for the chain to come up

```bash
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/app-pvc -n storage-task --timeout=60s
kubectl wait --for=condition=Ready pod/web -n storage-task --timeout=120s
```

Expected: both waits return. If the PVC stays Pending, compare its
class/size/modes against the PV; if it bound a pvc-... named PV
instead of app-pv, the class line was missing, delete and recreate
the claim (PVC spec is immutable).

## Step 5: write a file THROUGH the pod

```bash
kubectl exec web -n storage-task -- sh -c 'echo persistent > /usr/share/nginx/html/index.html'
```

Writing via the pod proves the whole chain: the file travels pod
mount -> claim -> PV -> `/mnt/app-data/index.html` on the NODE THE
POD RUNS ON. hostPath is per-node; on a two-node playground that is
the worker, not controlplane, which is exactly what the grader
checks.

## Step 6: prove it

```bash
kubectl get pv app-pv
kubectl get pvc,pod -n storage-task
bash lab.sh verify
```

Expected: `app-pv ... Bound ... app-pvc`, pod Running, verify all
green.

## What to remember for the exam

- No imperative create for PV/PVC; copy skeletons from the docs
  page "configure persistent volume storage".
- `storageClassName` must match on PV and PVC, and omitting it on
  the claim invites the default class to dynamically provision,
  stealing the bind from your static PV.
- Binding rules: same class, request <= capacity, compatible access
  modes. Check all three when a claim is Pending.
- Pods mount CLAIMS, not PVs; PVs are cluster-scoped, claims are
  namespaced.
- hostPath data lives only on the node the pod ran on; verify files
  on that node, not controlplane.
