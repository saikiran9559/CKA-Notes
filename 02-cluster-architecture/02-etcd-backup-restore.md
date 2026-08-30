# etcd backup and restore

etcd 3.4+ defaults to the v3 API, so `export ETCDCTL_API=3` is no
longer needed (older courses still teach it; it is harmless but
obsolete, like the v2 commands `etcdctl backup/mk/mkdir/set`).

In the exam, both commands live on the docs page at
`/docs/tasks/administer-cluster/configure-upgrade-etcd/`; Ctrl+F
"snapshot save" jumps to the backup command, "snapshot restore" to
the restore command.

What actually trips people is authentication. etcd only talks TLS, so
every etcdctl call needs the CA cert plus a client cert and key:

```sh
etcdctl snapshot save /backup/etcd.db \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key
```

Do not memorize the paths: read them from the static pod manifest at
`/etc/kubernetes/manifests/etcd.yaml` (look at `--cert-file`,
`--key-file`, `--trusted-ca-file`, `--data-dir`, `--listen-client-urls`).

Restore uses etcdutl, not etcdctl (the etcdctl restore subcommand is
deprecated; both binaries are on the control plane node):

```sh
etcdutl snapshot restore /backup/etcd.db \
  --data-dir /var/lib/etcd-restored
```

The docs-faithful order (from the "Restoring an etcd cluster"
section of the operating-etcd page): STOP all API servers, restore,
restart the API servers, and also restart kube-scheduler,
kube-controller-manager, and kubelet so nothing runs on stale data.
On a kubeadm cluster the apiserver is a static pod, so "stop" means
moving its manifest out of the watched folder:

```sh
mv /etc/kubernetes/manifests/kube-apiserver.yaml /tmp/   # apiserver stops
# ... run the etcdutl restore, edit etcd.yaml (below) ...
mv /tmp/kube-apiserver.yaml /etc/kubernetes/manifests/   # apiserver starts
systemctl restart kubelet                                # restarts components cleanly
```

No `systemctl daemon-reload` here: nothing systemd-side changed.
That command belongs to the OTHER variant, etcd running as a systemd
service (external etcd): there you `systemctl stop etcd` plus stop
the apiserver, restore, edit the unit/config to the new data dir,
then `systemctl daemon-reload && systemctl restart etcd` because a
unit file changed. Labs on kubeadm clusters often accept the short
flow (restore + edit etcd.yaml, no explicit stop); do the full
sequence when the question stresses correctness.

Then point etcd at the new data dir by editing
`/etc/kubernetes/manifests/etcd.yaml`. This is the part that costs
people points, so here is the relevant slice of a real kubeadm
manifest with the ONE line to change:

```yaml
spec:
  containers:
  - command:
    - etcd
    - --cert-file=/etc/kubernetes/pki/etcd/server.crt
    - --data-dir=/var/lib/etcd          # leave this alone
    # ...more flags...
    volumeMounts:
    - mountPath: /var/lib/etcd          # leave this alone
      name: etcd-data
    - mountPath: /etc/kubernetes/pki/etcd
      name: etcd-certs
  volumes:
  - hostPath:
      path: /etc/kubernetes/pki/etcd
      type: DirectoryOrCreate
    name: etcd-certs
  - hostPath:
      path: /var/lib/etcd-restored     # <-- CHANGE ONLY THIS LINE
      type: DirectoryOrCreate
    name: etcd-data
```

Change only the `hostPath.path` of the `etcd-data` volume to the
restored directory. Do NOT touch `--data-dir` or the `volumeMounts`:
those are paths INSIDE the container, and the hostPath mount maps the
new host directory onto the same in-container path. Changing all
three "to be consistent" is a classic way to break it.

Saving the file is enough: the kubelet watches the manifests folder
and restarts the static pod itself. Verify with
`kubectl get pods -n kube-system` (etcd pod Running, then apiserver
recovers) and check workloads came back.

If etcdctl is not installed on the host, run it inside the etcd pod:

```sh
kubectl exec etcd-<node-name> -n kube-system -- sh -c \
  "etcdctl get / --prefix --keys-only --limit=10 \
   --cacert=/etc/kubernetes/pki/etcd/ca.crt \
   --cert=/etc/kubernetes/pki/etcd/server.crt \
   --key=/etc/kubernetes/pki/etcd/server.key"
```

Health check: `etcdctl endpoint health` (same cert flags).
