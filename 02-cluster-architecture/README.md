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
- [ ] Manage the lifecycle of clusters (kubeadm upgrade, drain and
  uncordon)
- [ ] Implement and configure a highly-available control plane
- [ ] Use Helm and Kustomize to install cluster components
- [ ] Understand extension interfaces (CNI, CSI, CRI)
- [ ] Understand CRDs, install and configure operators
- [ ] etcd backup and restore: [02-etcd-backup-restore.md](02-etcd-backup-restore.md)
- [ ] Admission controllers:
  [03-admission-controllers.md](03-admission-controllers.md)
