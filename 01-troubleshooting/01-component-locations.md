# Where control plane components live

Half of cluster troubleshooting is knowing where a component runs and
where its config sits. On a kubeadm cluster:

| Component | Runs as | Config / inspect |
|---|---|---|
| kube-apiserver | static pod | `/etc/kubernetes/manifests/kube-apiserver.yaml` |
| kube-controller-manager | static pod | `/etc/kubernetes/manifests/kube-controller-manager.yaml` |
| kube-scheduler | static pod | `/etc/kubernetes/manifests/kube-scheduler.yaml` |
| etcd | static pod | `/etc/kubernetes/manifests/etcd.yaml` |
| kubelet | systemd service, NOT a pod | `systemctl status kubelet`, logs via `journalctl -u kubelet`, config at `/var/lib/kubelet/config.yaml` |
| kube-proxy | DaemonSet in kube-system | `kubectl -n kube-system get ds kube-proxy`; config in the kube-proxy ConfigMap |
| CoreDNS | Deployment in kube-system | `kubectl -n kube-system get deploy coredns`; Corefile in the coredns ConfigMap |

Consequences that answer exam questions:

- Static pods are managed by the kubelet, not the API server. Fixing
  a broken scheduler means editing its manifest file on the node; the
  kubelet restarts it on save. `kubectl delete` on a static pod does
  nothing lasting (it comes back, because the file is still there).
- Static pod names carry the node name suffix:
  `kube-apiserver-<node-name>`.
- If the API server itself is down, kubectl is dead too; go to the
  node and use `crictl ps -a` and `crictl logs` plus
  `journalctl -u kubelet`.
- See the effective flags of any component with
  `ps aux | grep <component>` or by reading its manifest.
- Clusters not built with kubeadm may run all components as systemd
  services instead (`/etc/systemd/system/`); check with
  `systemctl list-unit-files | grep kube`.

The KodeKloud Core Concepts videos on these components (API server,
controller manager, scheduler, kubelet, kube-proxy) contain little
beyond this table; if you know Kubernetes day to day, reading this is
enough, and if you want the refresher anyway, they total under 20
minutes and are comfortable at 1.5x-2x speed.
