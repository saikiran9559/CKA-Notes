# crictl: debugging when kubectl cannot help

When it shows up: the apiserver is down (kubectl dead) and you must
find out why from the node, or a container misbehaves below
Kubernetes' line of sight. crictl speaks CRI directly to containerd,
the same socket the kubelet uses, so it works whenever containerd
runs, cluster healthy or not.

## Setup facts

Config: `/etc/crictl.yaml`, normally
`runtime-endpoint: unix:///run/containerd/containerd.sock`. On
kubeadm/exam nodes it is pre-configured; if crictl whines about
endpoints, that file is why. Run it as root.

## The commands that matter

```sh
crictl ps                 # running containers (NAME, STATE, POD columns)
crictl ps -a              # INCLUDING exited ones; the crashed apiserver
                          # you are hunting is only visible with -a
crictl logs <container-id>        # stdout/stderr, kubectl logs equivalent
crictl logs --tail 30 <id>
crictl inspect <id>       # full config+state JSON: mounts, env, exit code
crictl pods               # pod sandboxes (pause containers)
crictl images             # what is already pulled
crictl exec -it <id> sh   # exec when kubectl exec cannot reach
```

IDs come from the first column of ps; the NAME column carries the
container name and the POD column the pod, so grep works:
`crictl ps -a | grep apiserver`.

## The dead-apiserver drill (THE crictl scenario)

kubectl says connection refused to :6443. On the control plane:

```sh
crictl ps -a | grep kube-apiserver     # exited? restarting? absent?
crictl logs <its-id> | tail -20        # the actual startup error:
                                       # bad flag, bad cert path, etcd unreachable
journalctl -u kubelet | grep -i apiserver   # if no container AT ALL:
                                       # the manifest never parsed
```

Fix is almost always in
`/etc/kubernetes/manifests/kube-apiserver.yaml`; save and the
kubelet recreates the container. Watch recovery with
`crictl ps | grep apiserver` until RUNNING, then kubectl returns.

Mapping to the static pod ladder: container exists and exits =
crictl logs tells you why; no container at all = kubelet journal
(manifest problem); kubectl works = you did not need crictl.

## Boundaries worth knowing

- crictl SEES what the kubelet created; it does not know about
  Deployments or Services, only pods/containers on THIS node.
- Do not crictl rm/stop containers the kubelet manages as a "fix";
  the kubelet recreates them and you have only added noise. Change
  the manifest or the workload instead. Read-only use (ps, logs,
  inspect) is the 99% case.
- Old courses use docker ps; dockershim is gone, crictl is the
  replacement, same muscle memory (`ps -a`, `logs`, `exec`).
