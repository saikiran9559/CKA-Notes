# Q12: Node NotReady, fix the kubelet

**Domain:** Troubleshooting | **Weight:** 8% | **Time:** ~12 min
**Quick Reference:** [Troubleshooting Clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/) | [kubelet](https://kubernetes.io/docs/reference/command-line-tools-reference/kubelet/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (node01 confirmed NotReady). Start your timer!`

## Task

There seems to be an issue with the kubelet on node `node01`; it is
not running.

1. Fix the kubelet and confirm that the node is available in Ready
   state afterwards.
2. Create a Pod called `success` in Namespace `default` of image
   `nginx:1-alpine` and confirm it runs on `node01`.

You can connect to the worker with `ssh node01`.

## Acceptance criteria

- [ ] kubelet active (running) on node01
- [ ] node01 Ready
- [ ] Pod `success` Running on node01

## Hints

<details><summary>Hint 1: the triage order</summary>
On node01: `systemctl status kubelet` (dead? failed?), then
`journalctl -u kubelet --no-pager | tail -30`. An exit status 203
means systemd could not even EXECUTE the binary; check the path in
the unit files.
</details>

<details><summary>Hint 2: where the start command lives</summary>
`systemctl cat kubelet` shows the unit plus drop-ins. The ExecStart
override is in the 10-kubeadm.conf drop-in. Compare the binary path
there with `which kubelet`. After fixing:
`systemctl daemon-reload && systemctl restart kubelet`.
</details>
