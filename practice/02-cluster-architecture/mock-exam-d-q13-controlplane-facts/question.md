# Q13: Document the control plane configuration

**Domain:** Cluster Architecture | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [kubeadm config](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-config/) | [kube-apiserver](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/) | [Operating etcd clusters for Kubernetes](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

An auditor asks for the cluster's core configuration facts. Write
them into `/opt/course/13/cluster-facts.txt` EXACTLY in this
format (one `key: value` per line):

```
service-cidr: <the apiserver's service-cluster-ip-range>
node01-pod-cidr: <the podCIDR assigned to node01 (Node object)>
etcd-data-dir: <the --data-dir etcd runs with>
etcd-client-cert-auth: <value of etcd's --client-cert-auth flag>
cluster-name: <clusterName from the kubeadm-config ConfigMap>
```

## Acceptance criteria

- [ ] All five lines present and factually correct for THIS cluster

## Hints

<details><summary>Hint 1: three sources, know them all</summary>
Static pod manifests in `/etc/kubernetes/manifests/` answer the
apiserver and etcd flags (grep for service-cluster-ip-range,
data-dir, client-cert-auth). The Node object answers
`k get node node01 -o jsonpath='{.spec.podCIDR}'`.
</details>

<details><summary>Hint 2: the kubeadm view</summary>
kubeadm stores its ClusterConfiguration in ConfigMap
`kubeadm-config` in kube-system:
`k -n kube-system get cm kubeadm-config -o yaml | grep clusterName`.
The same CM also records the serviceSubnet; it should agree with
the apiserver flag.
</details>
