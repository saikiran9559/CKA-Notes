# Q13 walkthrough: etcd snapshot and restore

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

etcd holds the entire cluster state; a snapshot is a point-in-time
copy of that state, and a restore rolls EVERYTHING back to it. On a
kubeadm cluster etcd is a static pod whose manifest
(`/etc/kubernetes/manifests/etcd.yaml`) tells you two things you
need: the TLS flags for etcdctl, and the hostPath that backs the
data dir. The restore never touches the live data dir: you restore
the snapshot into a NEW directory, then repoint the etcd-data
hostPath at it; the kubelet restarts etcd and the apiserver
reconnects. Proof of a REAL restore is the deleted object coming
back with its ORIGINAL UID, which recreating it could never do.

## Step 1: record the etcdctl version

```bash
etcdctl version > /opt/course/13/etcd-version
cat /opt/course/13/etcd-version
```

Expected: `etcdctl version: 3.x.x` plus the API version line. Easy
points; do the trivial sub-task first and move on.

## Step 2: read the cert flags from the etcd manifest

```bash
cat /etc/kubernetes/manifests/etcd.yaml
```

Expected: among the flags, `--cert-file`, `--key-file`,
`--trusted-ca-file` under `/etc/kubernetes/pki/etcd/`, the
endpoint `https://127.0.0.1:2379`, and `--data-dir=/var/lib/etcd`.
etcd requires client TLS, so every etcdctl call needs these three
paths; also note the data dir, you will need it in step 5.

## Step 3: take the snapshot

```bash
ETCDCTL_API=3 etcdctl snapshot save /opt/course/13/etcd-backup.db \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key
```

Expected: `Snapshot saved at /opt/course/13/etcd-backup.db`. This
exact command is in the docs under "etcd backup"; search it there
instead of memorizing the flags.

## Step 4: simulate the accident

```bash
kubectl -n project-bern delete deploy backup-target
```

Expected: the Deployment is gone. The task forbids recreating it;
the only way to get its original UID back is the snapshot.

## Step 5: restore the snapshot into a NEW directory

```bash
etcdutl snapshot restore /opt/course/13/etcd-backup.db --data-dir /var/lib/etcd-backup
```

(solution.sh falls back to `ETCDCTL_API=3 etcdctl snapshot restore`
with the same arguments if `etcdutl` is not installed.) Expected: a
few log lines and a populated `/var/lib/etcd-backup`. The target
dir must NOT exist beforehand; restore refuses to write into a
non-empty directory, and you never restore over the live
`/var/lib/etcd`.

## Step 6: point the etcd static pod at the restored data

```bash
sed -i "s|path: /var/lib/etcd$|path: /var/lib/etcd-backup|" /etc/kubernetes/manifests/etcd.yaml
```

In the exam, edit the manifest in vim: find the `etcd-data` volume
and change its `hostPath.path` from `/var/lib/etcd` to
`/var/lib/etcd-backup`. Only the hostPath changes: `--data-dir`
stays `/var/lib/etcd` INSIDE the container, because the hostPath
decides what actually backs that mount. Saving the file makes the
kubelet restart the etcd static pod on the new data.

## Step 7: wait out the apiserver flap, then check

```bash
watch crictl ps                         # etcd and kube-apiserver both back
kubectl get deploy -n project-bern
```

Expected: for up to ~90 seconds the apiserver crashloops while etcd
flips over; that is normal, do not start "fixing" it. Then
`backup-target` is listed again. Its UID matches the original
because the object was restored from state, not recreated.

## Step 8: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green, including the original-UID check on the
Deployment and healthy etcd plus apiserver.

## What to remember for the exam

- Snapshot needs the three TLS flags plus
  `--endpoints=https://127.0.0.1:2379`; read them straight out of
  `/etc/kubernetes/manifests/etcd.yaml`, and the full command is in
  the docs under "etcd backup".
- Restore with `etcdutl snapshot restore` into a NEW, non-existing
  data dir, never over the live one.
- The switch-over is one edit: the `etcd-data` hostPath in the etcd
  static pod manifest. Container-side `--data-dir` stays unchanged.
- Expect the apiserver to be down ~1 minute after the manifest
  edit; `watch crictl ps` and wait, kubectl errors there are normal.
- A restore rolls back the WHOLE cluster: on the real exam do etcd
  restore questions last, and verify with an object's UID.
