# Q05 walkthrough: StorageClass and a Job with a dynamic PVC

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Dynamic provisioning inverts Q4's flow: nobody writes a PV. The PVC
names a StorageClass, and when the claim needs satisfying, the
class's provisioner creates the PV on the fly. Two class settings
drive this task. `reclaimPolicy: Retain` on the StorageClass is what
"keep the PV even if the PVC is deleted" means; dynamically created
PVs inherit the policy at creation time. `volumeBindingMode:
WaitForFirstConsumer` delays provisioning until a pod using the claim
is actually scheduled, so a Pending PVC before the Job runs is
EXPECTED, not a failure. Last piece: Job specs are immutable, so
re-running a Job always means delete and recreate.

## Step 1: create the StorageClass

Check how existing classes look (`kubectl get sc`), then docs search
"storage class" for an example with all three fields side by side:

```bash
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: local-backup
provisioner: rancher.io/local-path
reclaimPolicy: Retain                 # PV survives PVC deletion
volumeBindingMode: WaitForFirstConsumer
EOF
```

Field by field: the provisioner is dictated by the task and must
match the installed local-path provisioner exactly; `Retain` encodes
the "prevent possible data loss" requirement (the default is Delete);
`WaitForFirstConsumer` is dictated too. Note provisioner,
reclaimPolicy and volumeBindingMode sit at the TOP level of a
StorageClass, not under spec.

## Step 2: rewrite the Job file to use a PVC

In the exam you would `vim /opt/course/5/backup.yaml` and change the
`emptyDir: {}` volume into a `persistentVolumeClaim`, then prepend
the PVC itself. The finished file:

```bash
cat > /opt/course/5/backup.yaml <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: backup-pvc
  namespace: project-bern
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: local-backup
  resources:
    requests:
      storage: 50Mi
---
apiVersion: batch/v1
kind: Job
metadata:
  name: backup-runner
  namespace: project-bern
spec:
  backoffLimit: 2
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: backup
        image: busybox:1.36
        command:
        - sh
        - -c
        - "cp /etc/hostname /backup/backup.txt && echo backup written && ls -l /backup"
        volumeMounts:
        - name: backup-vol
          mountPath: /backup
      volumes:
      - name: backup-vol
        persistentVolumeClaim:        # was: emptyDir: {}
          claimName: backup-pvc
EOF
```

The PVC names the new class explicitly (this is dynamic provisioning,
so unlike Q4 you WANT a storageClassName) and requests the dictated
50Mi. In the Job, only the volume source changes; the container,
mount path and command stay untouched, which is the safe way to edit
a provided manifest.

## Step 3: delete the old Job and deploy

```bash
kubectl delete job backup-runner -n project-bern --ignore-not-found
kubectl apply -f /opt/course/5/backup.yaml
```

Expected: old job deleted, then `backup-pvc created` and
`backup-runner created`. Applying over the existing Job would be
rejected: job pod templates are immutable, hence the delete first.

## Step 4: wait for completion, then inspect the chain

```bash
kubectl wait --for=condition=complete job/backup-runner -n project-bern --timeout=120s
kubectl get sc local-backup
kubectl get pvc,pv -n project-bern 2>/dev/null; kubectl get pv | grep local-backup || true
```

Expected: `job.batch/backup-runner condition met`; the class listed
with RECLAIMPOLICY Retain and WaitForFirstConsumer; `backup-pvc`
Bound to a PV named `pvc-<uuid>` (the auto-generated name proves it
was dynamically provisioned, not hand-made) with reclaim policy
Retain. If the PVC sat Pending forever, you would check the Job pod
events, because with WaitForFirstConsumer the pod must schedule
before any PV appears.

## Step 5: prove it

```bash
bash lab.sh verify
```

Checks: all three SC fields, PVC bound with 50Mi and the right class,
PV dynamically provisioned with Retain, Job completed.

## What to remember for the exam

- "Keep the PV even if the PVC is deleted" = `reclaimPolicy: Retain`
  on the StorageClass; dynamic PVs inherit it at creation.
- WaitForFirstConsumer: a Pending PVC before any consumer pod exists
  is normal; do not "fix" it.
- Job specs are immutable; re-run = delete + apply, never edit.
- StorageClass fields are top-level (no spec block); provisioner
  strings must match exactly.
- A PV named `pvc-<uuid>` is the signature of dynamic provisioning;
  graders use it to catch hand-created PVs.
