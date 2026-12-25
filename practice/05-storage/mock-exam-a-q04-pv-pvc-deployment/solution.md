# Q04 walkthrough: PV, PVC and a Deployment that mounts it

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Static provisioning is a matching game: the binder pairs a PVC with a
PV whose capacity, accessModes and storageClassName are compatible.
"No storageClassName defined" on both sides makes them match on empty
class. The trap: on a cluster WITH a default StorageClass, a PVC that
OMITS storageClassName gets the default injected by admission, and
the PVC then waits for a dynamically provisioned volume instead of
binding your PV. Setting `storageClassName: ""` explicitly on the PVC
opts out of defaulting and forces static binding. The Deployment then
consumes the claim like any volume: a `persistentVolumeClaim` entry
in `volumes`, a `volumeMounts` entry in the container.

## Step 1: create PV, PVC and Deployment in one apply

Docs search "persistent volume" -> "Configure a Pod to Use a
PersistentVolume for Storage" has copyable PV and PVC examples. The
finished objects:

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: earth-pv
spec:
  capacity:
    storage: 2Gi
  accessModes:
  - ReadWriteOnce
  hostPath:
    path: "/Volumes/Data"
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: earth-pvc
  namespace: project-t230
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: ""        # force static binding even with a default SC
  resources:
    requests:
      storage: 2Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: earth-web
  namespace: project-t230
  labels: {app: earth-web}
spec:
  replicas: 2
  selector:
    matchLabels: {app: earth-web}
  template:
    metadata:
      labels: {app: earth-web}
    spec:
      containers:
      - name: web
        image: httpd:2-alpine
        volumeMounts:
        - name: data
          mountPath: /tmp/earth-data
      volumes:
      - name: data
        persistentVolumeClaim:
          claimName: earth-pvc
EOF
```

Field by field, against the task:

- PV: capacity 2Gi, ReadWriteOnce, `hostPath.path: /Volumes/Data`,
  and NO storageClassName line, exactly as dictated. PVs are
  cluster-scoped, so no namespace.
- PVC: same accessMode and a 2Gi request so it fits the PV.
  `storageClassName: ""` is the empty string, not an omission; this
  is what defeats default-class injection (see mental model).
- Deployment: 2 replicas, image `httpd:2-alpine`, mount path
  `/tmp/earth-data`. The `volumes.name: data` must match
  `volumeMounts.name: data`; the PVC is referenced by `claimName`.

## Step 2: wait for the bind and the rollout

```bash
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/earth-pvc -n project-t230 --timeout=60s
kubectl rollout status -n project-t230 deploy/earth-web --timeout=120s
```

Expected: `persistentvolumeclaim/earth-pvc condition met`, then
`deployment "earth-web" successfully rolled out`. The order matters
for diagnosis: if the PVC never binds, the pods stay Pending with a
`FailedScheduling ... unbound PersistentVolumeClaims` event, and the
fault is in step 1's PV/PVC matching, not the Deployment.

## Step 3: inspect the result

```bash
kubectl get pv,pvc,pod -n project-t230
```

Expected: `earth-pv` STATUS Bound with CLAIM
`project-t230/earth-pvc`, `earth-pvc` Bound to VOLUME `earth-pv`, and
two `earth-web-*` pods Running. If the PVC shows a STORAGECLASS name
here, the empty-string trick was missed and it bound (or is waiting
to bind) elsewhere.

## Step 4: prove it

```bash
bash lab.sh verify
```

Checks: PV spec fields, PVC bound to `earth-pv` specifically, 2 ready
replicas with the right image and mount path.

## What to remember for the exam

- PVC Pending plus a default StorageClass in the cluster: set
  `storageClassName: ""` on the PVC; an omitted field gets defaulted,
  an empty string does not.
- Binding needs compatible accessModes and PV capacity >= PVC
  request; a typo in either leaves both Pending forever.
- PVs are cluster-scoped, PVCs are namespaced; putting a namespace on
  a PV is ignored, forgetting it on the PVC binds in `default`.
- Pods Pending with "unbound PersistentVolumeClaims" events: fix the
  storage objects first, the Deployment is fine.
- The volumes/volumeMounts `name` pairing is what connects mount to
  claim; the claimName alone is not enough.
