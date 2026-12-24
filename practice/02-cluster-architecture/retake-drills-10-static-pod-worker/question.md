# Drill 10: Static Pod on the WORKER node

**Domain:** Cluster Architecture | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [Create Static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/) | [Set Kubelet Parameters Via A Configuration File](https://kubernetes.io/docs/tasks/administer-cluster/kubelet-config-file/)
**Playground:** tile "Kubernetes" (2-node kubeadm) REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

A node-local watchdog must run on `node01` as a STATIC Pod (managed
by that node's kubelet, not by the API server). Do not assume the
manifest directory; read it from the node's own kubelet config.

1. On node01, find the kubelet's `staticPodPath` from its config
   file and write the value into `/opt/course/r10/path.txt`
   (on the controlplane)
2. Create a static Pod `node-watchdog` on node01: image
   `busybox:1.36`, command
   `sh -c "while true; do date >> /tmp/watchdog.log; sleep 30; done"`
3. The mirror Pod must appear via the API as
   `node-watchdog-node01` and be Running
4. Show what "kubelet-managed" means: `kubectl delete` the mirror
   Pod and confirm it comes back by itself; write the name of its
   OWNER (from ownerReferences.kind) into
   `/opt/course/r10/owner.txt`

## Acceptance criteria

- [ ] path.txt matches node01's actual staticPodPath
- [ ] Manifest present on node01; mirror pod Running
- [ ] Mirror pod survives kubectl delete (recreated by the kubelet)
- [ ] owner.txt says Node

## Hints

<details><summary>Hint 1: reading the node's kubelet config</summary>
`ssh node01 grep staticPodPath /var/lib/kubelet/config.yaml`
(kubeadm default: /etc/kubernetes/manifests, same as the
controlplane, but READ it, do not guess; some clusters change it).
Write the manifest to that directory ON node01.
</details>

<details><summary>Hint 2: mirror pod mechanics</summary>
The API object is a MIRROR: name suffixed with the node name,
ownerReference kind Node, and deleting it only deletes the mirror;
the kubelet recreates it from the file within seconds. The only
real delete is removing the FILE.
</details>
