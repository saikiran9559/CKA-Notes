# Scenario 03: Node NotReady (kubelet crash-looping)

**Domain:** Troubleshooting | **Difficulty:** Hard | **Time:** ~12 min
**Playground:** 2-node (kubernetes-kubeadm-2nodes) REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (node confirmed NotReady). Start your timer!`

## Task

The worker node has gone `NotReady`. Unlike the simple case, the
kubelet is NOT merely stopped; something is wrong with its
configuration and it cannot start.

Fix the node so that:
- the kubelet runs cleanly on the worker
- the node reports `Ready`

## Acceptance criteria

- [ ] worker node Ready
- [ ] kubelet active (running) on the worker, not restarting
- [ ] the fix was in the kubelet CONFIG, not a reinstall

## Hints

<details><summary>Hint 1: the drill order</summary>
`k describe node <worker>`: Ready=Unknown, kubelet silent. ssh in:
`systemctl status kubelet` shows activating (auto-restart), i.e.
crash-looping, so there IS an error to read:
`journalctl -u kubelet --no-pager | tail -30`.
</details>

<details><summary>Hint 2: reading the journal error</summary>
Look for "failed to load Kubelet config" or a missing-file error
naming a path. Compare the path in
`/var/lib/kubelet/config.yaml` (key `clientCAFile`) with what
actually exists in /etc/kubernetes/pki/ on the worker. Fix the
path, `systemctl restart kubelet`.
</details>
