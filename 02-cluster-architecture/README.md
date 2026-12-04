# Cluster Architecture, Installation & Configuration (25%)

One file per topic in this folder; the checklist below links to a
topic's notes once they exist. Start with
[01-components.md](01-components.md): every control plane component as a
one-line memory hook, plus the create-a-deployment flow end to end.

## Checklist

- [ ] Manage role based access control (Role, ClusterRole, bindings,
  kubectl auth can-i)
- [ ] Prepare underlying infrastructure to install a Kubernetes
  cluster (swap off, kernel modules, container runtime)
- [ ] Create and manage clusters with kubeadm (init, join tokens)
- [ ] Node maintenance, drain/cordon/uncordon:
  [04-node-maintenance.md](04-node-maintenance.md)
- [ ] Cluster upgrade with kubeadm:
  [05-cluster-upgrade-kubeadm.md](05-cluster-upgrade-kubeadm.md)
- [ ] Implement and configure a highly-available control plane
- [ ] Use Helm and Kustomize to install cluster components
- [ ] Understand extension interfaces (CNI, CSI, CRI)
- [ ] Understand CRDs, install and configure operators
- [ ] etcd backup and restore: [02-etcd-backup-restore.md](02-etcd-backup-restore.md)
- [ ] Admission controllers:
  [03-admission-controllers.md](03-admission-controllers.md)
- [ ] The kubelet: config layers, NotReady drill, journalctl:
  [06-kubelet.md](06-kubelet.md)
- [ ] crictl and node-level debugging (dead apiserver drill):
  [07-crictl-node-debugging.md](07-crictl-node-debugging.md)
- [ ] Certificates: locations, reading, expiry, renewal:
  [08-certificates.md](08-certificates.md)
- [ ] Audit policy: levels, rule ordering, apiserver wiring:
  [09-audit-policy.md](09-audit-policy.md)
- [ ] Pod Security Standards: profiles and namespace labels:
  [10-pod-security-standards.md](10-pod-security-standards.md)
