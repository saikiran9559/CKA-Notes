# Q12 walkthrough: migrate data between two PersistentVolumes

`solution.sh` runs the fix end to end; this file explains each step
and WHY one Job pod can straddle both volumes.

## The mental model first

Three realizations carry this task:

1. A single pod can mount MANY PVCs at once. ReadWriteOnce limits
   which NODES a volume can attach to, not how many mounts one pod
   makes. So a migration Job simply mounts old at `/old` and new at
   `/new` and copies.
2. `storageClassName` on a PV/PVC pair is a binding filter: the new
   PVC with class `new-data` can only bind the new PV, and can never
   accidentally grab `old-data-pv`. Matching class names, capacity,
   and access mode is what makes static binding deterministic.
3. `cp -a /old/. /new/` copies EVERYTHING including dotfiles and
   preserves attributes; `cp -a /old/* /new/` silently skips hidden
   files. The task also demands copy, not move: the old data stays.

## Step 1: create the new PV, the new PVC, and the Job in one apply

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: new-data-pv
spec:
  capacity:
    storage: 2Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: new-data
  hostPath:
    path: /opt/data-new
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: new-data-pvc
  namespace: project-disk
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: new-data
  resources:
    requests:
      storage: 2Gi
---
apiVersion: batch/v1
kind: Job
metadata:
  name: migrate-data
  namespace: project-disk
spec:
  backoffLimit: 2
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: migrate
        image: busybox:1.36
        command: ["sh", "-c", "cp -a /old/. /new/ && echo copied: && ls -l /new"]
        volumeMounts:
        - name: old
          mountPath: /old
          readOnly: true          # the source is never written
        - name: new
          mountPath: /new
      volumes:
      - name: old
        persistentVolumeClaim:
          claimName: old-data-pvc
      - name: new
        persistentVolumeClaim:
          claimName: new-data-pvc
EOF
```

Reasoning per dictated field:

- PV: `2Gi`, `ReadWriteOnce`, `hostPath: /opt/data-new`,
  `storageClassName: new-data`, all straight from the task. PVs are
  cluster-scoped: no namespace on the PV, only on the PVC.
- PVC: same class, same access mode, request no larger than the PV's
  capacity; that triple is what lets the binder pair them. The PVC
  lives in `project-disk` because pods can only use claims from
  their own namespace.
- Job pod: `restartPolicy: Never` (Jobs reject the default Always),
  `backoffLimit: 2` caps retries if the copy script fails.
- Two `volumes` entries, each naming a claim; two `volumeMounts`
  wiring them to `/old` and `/new`. The old mount is `readOnly: true`
  as a guard: a migration must never write to its source.
- The command `cp -a /old/. /new/`: `/old/.` (not `/old/*`) includes
  dotfiles; `-a` preserves ownership, modes, and timestamps. The
  trailing `ls -l /new` puts proof into the Job logs.

## Step 2: wait for binding and completion

```bash
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/new-data-pvc -n project-disk --timeout=60s
kubectl wait --for=condition=complete job/migrate-data -n project-disk --timeout=120s
```

Expected: both waits return. If the Job pod instead sits Pending,
`kubectl describe pod` will say which PVC it cannot find; a typo in
`claimName` is the usual cause. An unbound PVC also parks the pod in
Pending, which is why the PVC bind is checked first.

## Step 3: read the Job logs

```bash
kubectl -n project-disk logs job/migrate-data
```

Expected: `copied:` followed by an `ls -l /new` listing that shows
the planted data file. This is the in-cluster proof the copy ran;
the grader additionally checks the file content is identical on the
NEW volume and still present on the OLD one (copy, not move: nothing
in the command deletes from `/old`).

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: new PV/PVC Bound with dictated specs, Job complete
with both claims mounted, data identical on new, data intact on old.

## What to remember for the exam

- RWO restricts node attachment, not mounts: one pod can mount any
  number of PVCs, which is the standard migration pattern.
- Static binding needs the PVC and PV to agree on storageClassName,
  accessModes, and a capacity the PV can satisfy; the class name
  doubles as a do-not-cross filter between old and new storage.
- `cp -a /src/. /dst/` is the exam-safe copy: dotfiles included,
  attributes preserved. `/src/*` misses hidden files.
- Job pods need `restartPolicy: Never` or `OnFailure`; mount the
  source volume readOnly when the task says the original must
  survive.
- Job pod Pending almost always means a PVC problem: describe the
  pod and check `claimName` spelling and the PVC's Bound status.
