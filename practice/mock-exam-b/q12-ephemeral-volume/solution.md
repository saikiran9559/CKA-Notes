# Q12 walkthrough: generic ephemeral volume for a scratch workload

`solution.sh` runs the fix end to end; this file explains each step
and WHY each dictated field is what it is.

## The mental model first

A generic ephemeral volume is a PVC TEMPLATE embedded directly in
the Pod spec. When the Pod is created, the ephemeral controller
creates a real PVC named `<pod-name>-<volume-name>` (here:
renderer-cache-vol), stamps it with an ownerReference to the Pod,
and the normal provisioner (local-path in this lab) binds it like
any other claim. Delete the Pod and the PVC is garbage-collected
with it. Compared to emptyDir you get StorageClass control, size
requests, and (where supported) snapshots; compared to a standalone
PVC you get automatic cleanup. That ownership plus the name pattern
is exactly what this question grades.

## Step 1: create the Pod with the embedded claim template

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: renderer
  namespace: project-vault
spec:
  containers:
  - name: renderer
    image: busybox:1.36
    command: ["sh", "-c", "date > /scratch/started; sleep 1d"]
    volumeMounts:
    - name: cache-vol
      mountPath: /scratch
  volumes:
  - name: cache-vol
    ephemeral:
      volumeClaimTemplate:
        spec:
          accessModes: ["ReadWriteOnce"]
          storageClassName: local-path
          resources:
            requests:
              storage: 200Mi
EOF
```

Field by field, against the task's dictation:

- `image: busybox:1.36` and the command: writes into `/scratch` and
  then sleeps, proving the mount is writable and keeping the Pod
  alive for grading.
- `volumes[0].name: cache-vol`: the name matters twice: the mount
  references it AND it becomes the suffix of the auto-created PVC
  (`renderer-cache-vol`).
- `ephemeral.volumeClaimTemplate.spec`: this is a verbatim PVC spec
  nested inside the Pod. Not `emptyDir` (no StorageClass control)
  and not `persistentVolumeClaim.claimName` (that would need a
  pre-existing claim nobody cleans up).
- `storageClassName: local-path`, `200Mi`, `ReadWriteOnce`: the
  exact values the task dictates; the grader compares all three on
  the resulting PVC.

## Step 2: wait for the Pod to be Ready

```bash
kubectl wait --for=condition=Ready pod/renderer -n project-vault --timeout=120s
```

Expected: `pod/renderer condition met`. Ready implies the whole
chain worked: controller created the PVC, local-path provisioned a
PV, the claim Bound, the kubelet mounted it. If this hangs, start
with `kubectl describe pvc -n project-vault` to see which link
failed.

## Step 3: inspect the auto-created PVC

```bash
kubectl get pvc -n project-vault
```

Expected:

```
NAME                 STATUS   ...   CAPACITY   ACCESS MODES   STORAGECLASS
renderer-cache-vol   Bound          200Mi      RWO            local-path
```

The name follows the `<pod>-<volume>` pattern, confirming the
ephemeral controller (not you) created it. A `kubectl get pvc
renderer-cache-vol -o yaml` would also show `ownerReferences`
pointing at the Pod: the cleanup guarantee.

## Step 4: record the PVC name

```bash
kubectl get pvc -n project-vault -o jsonpath='{.items[0].metadata.name}' \
  > /opt/course/12/pvc-name.txt
cat /opt/course/12/pvc-name.txt; echo
```

Expected: `renderer-cache-vol`. Reading it with jsonpath instead of
typing it avoids a typo in the answer file; it is the only PVC in
the namespace.

## Step 5: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green: the volume is `ephemeral` (not emptyDir,
not a plain claim ref), the PVC is Bound with the right size, class
and owner, and pvc-name.txt matches.

## What to remember for the exam

- Generic ephemeral volume = `ephemeral.volumeClaimTemplate.spec` in
  the Pod's volumes list; the spec inside is a normal PVC spec.
- The controller names the PVC `<pod>-<volume>` and sets an
  ownerReference to the Pod, so deleting the Pod deletes the claim.
- Choose it over emptyDir when a StorageClass must control placement
  or a size request matters; over a standalone PVC when the data
  must die with the Pod.
- Find the syntax fast: docs search "ephemeral volumes", section
  "generic ephemeral volumes"; do not try to remember it cold.
- If the Pod never goes Ready, debug the PVC first; a Pending claim
  (missing provisioner, wrong class name) blocks the mount.
