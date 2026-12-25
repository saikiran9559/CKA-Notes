# Scenario 06 walkthrough: local PV with nodeAffinity

`solution.sh` runs the fix end to end; this file explains each step
and WHY every dictated field is the way it is.

## The mental model first

A `local` PV is hostPath grown up: same idea (a directory on one
node's disk), but the PV CARRIES a mandatory `nodeAffinity` block
naming that node, so the SCHEDULER knows where the data lives and
places consuming pods there automatically. The companion pieces are
always the same: a StorageClass with provisioner
`kubernetes.io/no-provisioner` (nothing creates local PVs
dynamically) and `volumeBindingMode: WaitForFirstConsumer`, so the
bind decision waits for the pod and happens on the right node. The
payoff: the pod needs NO nodeSelector; the volume's affinity steers
it.

## Step 1: note the target node

Setup printed the target node and solution.sh reads it back:

```bash
TARGET=$(cat /tmp/.local-pv-target)
```

The node name lands inside the PV's nodeAffinity, so the heredoc
below is UNQUOTED to let `$TARGET` interpolate. On the exam you
would just hardcode the node name as the docs example does.

## Step 2: create all four objects

The local PV example WITH its nodeAffinity block lives on the docs
Volumes concepts page (search "local volumes"); copy it rather than
hand-typing nodeAffinity under pressure.

```bash
kubectl apply -f - <<EOF
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: local-disks
provisioner: kubernetes.io/no-provisioner
volumeBindingMode: WaitForFirstConsumer
---
apiVersion: v1
kind: PersistentVolume
metadata:
  name: local-pv
spec:
  capacity:
    storage: 1Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: local-disks
  local:
    path: /mnt/local-disk
  nodeAffinity:
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values: ["$TARGET"]
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: local-claim
  namespace: localns
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: local-disks
  resources:
    requests:
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: local-pod
  namespace: localns
spec:
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: disk
      mountPath: /disk
  volumes:
  - name: disk
    persistentVolumeClaim:
      claimName: local-claim
EOF
```

The load-bearing choices: `kubernetes.io/no-provisioner` declares
"these PVs are hand-made"; `WaitForFirstConsumer` delays binding
until a pod schedules; `local.path` (NOT hostPath) plus the
`nodeAffinity` block, which on a local PV is MANDATORY, the API
rejects the PV without it. The claim matches by class
`local-disks` and 500Mi <= 1Gi. The pod deliberately has NO
nodeSelector: landing on the target node anyway is the point being
graded.

## Step 3: wait in WaitForFirstConsumer order

```bash
kubectl wait --for=condition=Ready pod/local-pod -n localns --timeout=120s
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/local-claim -n localns --timeout=60s
```

Expected: pod Ready first, bind second. The claim stays Pending
until the pod exists; that is correct WFC behavior, not a bug. When
the pod schedules, the scheduler consults the PV's nodeAffinity,
places the pod on the target node, and the bind completes.

## Step 4: the proof write through the chain

```bash
kubectl exec local-pod -n localns -- sh -c 'echo pinned > /disk/proof.txt'
```

The file travels pod mount -> claim -> local PV ->
`/mnt/local-disk/proof.txt` on the target node, which the verifier
checks on that node's disk.

## Step 5: prove it

```bash
kubectl get pv,pvc -n localns
kubectl get pod local-pod -n localns -o wide
bash lab.sh verify
```

Expected: PVC Bound to local-pv, and the NODE column of the pod
shows the target node even though the pod spec never named it.
Verify all green.

## What to remember for the exam

- local PV = hostPath + a MANDATORY nodeAffinity block; the API
  rejects a local PV without it. Copy the example from the docs
  "local volumes" section.
- The standard pairing: provisioner `kubernetes.io/no-provisioner`
  and `volumeBindingMode: WaitForFirstConsumer`.
- The nodeAffinity key is `kubernetes.io/hostname`, operator `In`,
  values = the node name.
- The consuming pod needs no nodeSelector; the scheduler follows
  the volume. If asked "why did the pod land there", the PV is the
  answer.
- WFC claims are Pending until the pod schedules; create the pod
  before debugging the claim, and wait on the pod first.
