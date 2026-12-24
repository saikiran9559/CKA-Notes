# Q2: node01 NotReady, kubelet is fine

**Domain:** Troubleshooting | **Weight:** 7% | **Time:** ~12 min
**Quick Reference:** [Container Runtimes](https://kubernetes.io/docs/setup/production-environment/container-runtimes/) | [Debugging Kubernetes Nodes With crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (node01 confirmed NotReady). Start your timer!`

## Task

`node01` went NotReady. This time the kubelet service itself is
ACTIVE, so it is not a repeat of the usual kubelet fix.

1. Find the real cause from the kubelet's own logs on node01 and
   write the name of the failing component (the service name) into
   `/opt/course/2/failing-service.txt`
2. Fix it, make sure it would also survive a reboot
3. node01 must be Ready and able to run Pods again: create Pod
   `runtime-check` (image `nginx:1-alpine`) and confirm it runs on
   node01

You can connect with `ssh node01`.

## Acceptance criteria

- [ ] `failing-service.txt` names containerd
- [ ] containerd active AND enabled on node01
- [ ] node01 Ready; `runtime-check` Running on node01

## Hints

<details><summary>Hint 1: kubelet active but node dead?</summary>
On node01: `systemctl status kubelet` says active (running), but
`journalctl -u kubelet | tail -20` repeats CRI errors like
"connect: connection refused ... containerd.sock" or
"container runtime is down". The kubelet is only the agent; it
needs the CONTAINER RUNTIME underneath. `crictl ps` failing on the
node confirms it.
</details>

<details><summary>Hint 2: fix plus reboot-proofing</summary>
`systemctl start containerd` brings the node back within ~30s;
"survive a reboot" means also `systemctl enable containerd`.
Check with `systemctl is-enabled containerd`.
</details>
