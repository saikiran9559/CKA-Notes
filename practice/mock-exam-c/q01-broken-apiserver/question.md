# Q1: kubectl is dead: fix the kube-apiserver

**Domain:** Troubleshooting | **Weight:** 8% | **Time:** ~15 min
**Quick Reference:** [Troubleshooting Clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/) | [kube-apiserver](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/) | [Debugging Kubernetes Nodes With crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (apiserver confirmed down). Start your timer!`

## Task

Every kubectl command on the controlplane fails with a connection
error. The kube-apiserver is down after a colleague "tuned" its
configuration.

1. Diagnose WITHOUT kubectl (it cannot help you right now): use
   crictl, the kubelet logs and the container logs under
   `/var/log/pods/`
2. Write the exact faulty line from the apiserver manifest into
   `/opt/course/1/fault.txt` (the line, not the whole file)
3. Fix the manifest so the apiserver starts again
4. Confirm with `kubectl get nodes`

## Acceptance criteria

- [ ] `fault.txt` holds the broken manifest line
- [ ] kube-apiserver static pod Running, kubectl works
- [ ] All other controlplane components healthy

## Hints

<details><summary>Hint 1: the debugging chain without an apiserver</summary>
`crictl ps -a | grep apiserver` -> the container exits seconds after
start (or is missing). `crictl logs <id>` or
`cat /var/log/pods/kube-system_kube-apiserver*/kube-apiserver/*.log`
shows WHY it exits. If no container exists at all, the kubelet logs
tell you why: `journalctl -u kubelet | grep -i apiserver | tail`.
</details>

<details><summary>Hint 2: typical killer moves</summary>
The manifest is `/etc/kubernetes/manifests/kube-apiserver.yaml`. An
unknown flag makes the binary exit immediately with
"Error: unknown flag: ..." as the LAST line of the container log.
Compare flags against a reference (docs "kube-apiserver" or another
cluster's manifest). After saving, kubelet restarts the pod within
seconds; watch with `crictl ps | grep apiserver`.
</details>
