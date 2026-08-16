# Cluster Architecture, Installation & Configuration (25%)

## Checklist

- [ ] Manage role based access control (Role, ClusterRole, bindings,
  kubectl auth can-i)
- [ ] Prepare underlying infrastructure to install a Kubernetes
  cluster (swap off, kernel modules, container runtime)
- [ ] Create and manage clusters with kubeadm (init, join tokens)
- [ ] Manage the lifecycle of clusters (kubeadm upgrade, drain and
  uncordon)
- [ ] Implement and configure a highly-available control plane
- [ ] Use Helm and Kustomize to install cluster components
- [ ] Understand extension interfaces (CNI, CSI, CRI)
- [ ] Understand CRDs, install and configure operators
- [ ] etcd backup and restore with etcdctl

## Notes

### etcdctl: backup and restore

etcd 3.4+ defaults to the v3 API, so `export ETCDCTL_API=3` is no
longer needed (older courses still teach it; it is harmless but
obsolete, like the v2 commands `etcdctl backup/mk/mkdir/set`).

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

Then point etcd at the new data dir: edit the `hostPath` for the
`etcd-data` volume in `/etc/kubernetes/manifests/etcd.yaml`, and the
static pod restarts itself. Verify with
`kubectl get pods -n kube-system` and check workloads came back.

If etcdctl is not installed on the host, run it inside the etcd pod:

```sh
kubectl exec etcd-<node> -n kube-system -- sh -c \
  "etcdctl get / --prefix --keys-only --limit=10 \
   --cacert=/etc/kubernetes/pki/etcd/ca.crt \
   --cert=/etc/kubernetes/pki/etcd/server.crt \
   --key=/etc/kubernetes/pki/etcd/server.key"
```

Health check: `etcdctl endpoint health` (same cert flags).
