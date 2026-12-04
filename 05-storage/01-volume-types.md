# Volume types: emptyDir, hostPath, and friends

When it shows up: "share files between two containers in a pod",
"cache that survives container restarts", or as the building block
inside every PV question. Docs: search "volumes" on kubernetes.io
(`/docs/concepts/storage/volumes/`).

## The two you write from memory

```yaml
spec:
  containers:
  - name: app
    image: nginx
    volumeMounts:
    - name: cache          # must match a volumes entry by NAME
      mountPath: /cache
  volumes:
  - name: cache
    emptyDir: {}           # or hostPath below
```

- `emptyDir: {}`: born empty with the POD, dies with the pod,
  survives CONTAINER restarts inside it. The answer for "scratch
  space" and "share between containers in one pod" (both containers
  mount the same volume name). `emptyDir: {medium: Memory}` = tmpfs,
  counts against the container memory limit.
- `hostPath: {path: /data, type: DirectoryOrCreate}`: a directory
  on the NODE. Survives the pod, but ties data to one node; a
  rescheduled pod on another node sees different content. Exam labs
  use it because single-node clusters make it behave; real clusters
  avoid it for apps.

## The rest, as one-liners

- `configMap` / `secret` volumes: config as files, see
  [../04-workloads-scheduling/16-configmaps-and-secrets.md](../04-workloads-scheduling/16-configmaps-and-secrets.md)
- `persistentVolumeClaim`: mounts a claim, THE exam storage task,
  see [04-using-pvcs-in-pods.md](04-using-pvcs-in-pods.md)
- `local`: hostPath's grown-up sibling as a PV type; requires
  nodeAffinity on the PV so the scheduler knows where the data is
- `nfs`: server + path inline; appears in PV specs

Mount wrinkles worth knowing: `readOnly: true` goes on the
volumeMounts entry; `subPath: <dir>` mounts one subdirectory of a
volume (sidesteps "mount hides existing image content" surprises).
