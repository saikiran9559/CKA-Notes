# Scenario 03 walkthrough: new StorageClass, switch the default

`solution.sh` runs the fix end to end; this file explains each step
and WHY the order of operations matters.

## The mental model first

The "default" StorageClass is nothing magical: it is one annotation,
`storageclass.kubernetes.io/is-default-class: "true"`, and exactly
one class should carry it. Any PVC created WITHOUT a
storageClassName is stamped with the default class AT CREATION
TIME, permanently; flipping the default later does not re-stamp
existing claims. That makes order critical here: create the class,
flip the default, THEN create the claim. The second concept is
`WaitForFirstConsumer`: the claim stays Pending until a pod that
uses it schedules, so a Pending claim before the pod exists is
correct behavior, not a bug.

## Step 1: create the StorageClass

No imperative command exists for StorageClass; the 6-line skeleton
comes from the docs page "storage classes".

```bash
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: slow-storage
provisioner: rancher.io/local-path
reclaimPolicy: Delete
volumeBindingMode: WaitForFirstConsumer
EOF
```

All three spec-level fields are dictated: the provisioner string
must be exactly `rancher.io/local-path` (the playground's
provisioner), reclaimPolicy `Delete`, and the binding mode that
delays provisioning until a consumer pod appears. Note these fields
sit at the TOP level of the object, not under `spec`.

## Step 2: flip the default annotation, both directions

```bash
kubectl patch sc local-path   -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"false"}}}'
kubectl patch sc slow-storage -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
kubectl get sc
```

Expected: `(default)` appears ONLY next to slow-storage. Two
patches, not one: unsetting the old default matters as much as
setting the new one, because two defaults is an error state the
grader (and real clusters) reject. The docs page "change default
storage class" has both commands copyable.

## Step 3: create the claim WITHOUT a class, and the pod

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: quiet-claim
  namespace: scdemo
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 100Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: quiet-pod
  namespace: scdemo
spec:
  containers:
  - name: web
    image: nginx:1.27
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: quiet-claim
EOF
```

The claim deliberately has NO storageClassName line; the admission
controller fills in the current default, slow-storage. This only
works because step 2 already ran: a claim created BEFORE the flip
would have been stamped `local-path` forever, and the only repair
would be delete and recreate. The pod exists for two reasons: task
4 asks for it, and WaitForFirstConsumer needs a consumer before
anything binds.

## Step 4: wait in the right order

```bash
kubectl wait --for=condition=Ready pod/quiet-pod -n scdemo --timeout=120s
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/quiet-claim -n scdemo --timeout=60s
```

Expected: pod Ready first, then the claim Bound. The order is the
point: with WaitForFirstConsumer, provisioning starts only when the
pod schedules, so waiting on the claim first would just stare at
Pending. Pod schedules -> provisioner creates the PV -> claim
binds.

## Step 5: prove it

```bash
kubectl get sc,pvc -n scdemo
bash lab.sh verify
```

Expected: `(default)` only on slow-storage, `quiet-claim Bound`
with STORAGECLASS slow-storage, pod Running, verify all green.

## What to remember for the exam

- Default class = the annotation
  `storageclass.kubernetes.io/is-default-class: "true"`; flip it
  with two patches and verify exactly one `(default)` in
  `kubectl get sc`.
- PVCs are stamped with the default class at CREATION time; flip
  the default BEFORE creating the claim, or delete and recreate the
  claim.
- WaitForFirstConsumer means Pending-until-pod is normal; finish
  creating the consumer before debugging the claim.
- StorageClass fields (provisioner, reclaimPolicy,
  volumeBindingMode) are top-level, and there is no imperative
  create: copy the skeleton from the docs.
- Wait on the POD first under WaitForFirstConsumer; the bind
  follows the schedule, not the other way around.
