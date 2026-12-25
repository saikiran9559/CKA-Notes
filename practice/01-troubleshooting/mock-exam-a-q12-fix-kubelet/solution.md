# Q12 walkthrough: node NotReady, fix the kubelet

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A node is Ready only while its kubelet posts healthy status to the
API server. When the kubelet process itself cannot start, the node
goes NotReady and NOTHING in kubectl will tell you why: the answer
lives on the node, in systemd. The triage order is always the same:
`systemctl status` for the state and exit code, `journalctl -u
kubelet` for the actual error line, `systemctl cat kubelet` for
where the start command comes from. Exit code 203/EXEC has one
specific meaning: systemd could not even EXECUTE the configured
binary, so the ExecStart path is wrong, not the kubelet config.

## Step 1: confirm the symptom from the controlplane

```bash
kubectl get nodes
```

Expected: `node01 NotReady`. kubectl can say nothing more useful
than this; the kubelet is the thing that reports status, and it is
down. So go to the node.

## Step 2: check the service state on node01

```bash
ssh node01
systemctl status kubelet
```

Expected: `activating (auto-restart)` with
`Main PID ... status=203/EXEC`. Two facts fall out: systemd keeps
retrying (so the unit is enabled and loaded), and 203/EXEC means
the problem is the BINARY PATH in the unit, not anything inside
kubelet configuration. That narrows the search to the unit files.

## Step 3: read the actual error in the journal

```bash
journalctl -u kubelet --no-pager | tail -30
```

Expected:
`Failed to locate executable /usr/local/bin/kubelet: No such file or directory`.
Now compare with reality:

```bash
which kubelet     # /usr/bin/kubelet
```

The real binary is at `/usr/bin/kubelet`; the unit points at
`/usr/local/bin/kubelet`. Root cause found. Where exactly is that
wrong path written?

## Step 4: find the ExecStart in the drop-in

```bash
systemctl cat kubelet
```

Expected: the base unit plus the kubeadm drop-in
`kubelet.service.d/10-kubeadm.conf`, whose ExecStart line contains
`/usr/local/bin/kubelet`. Kubeadm installs the ExecStart override in
that drop-in; the base `kubelet.service` is not the file to edit.

## Step 5: fix the path and reload systemd

```bash
sed -i 's|/usr/local/bin/kubelet|/usr/bin/kubelet|g' \
  /usr/lib/systemd/system/kubelet.service.d/10-kubeadm.conf
systemctl daemon-reload
systemctl restart kubelet
systemctl is-active kubelet     # active
exit
```

(In the exam, edit the file in vim; the path may also be under
`/etc/systemd/system/kubelet.service.d/`.) The `daemon-reload` is
mandatory: systemd caches unit files, and a plain restart would
re-run the OLD ExecStart and fail with 203 again.

## Step 6: confirm the node and schedule the proof pod

Back on the controlplane:

```bash
kubectl wait --for=condition=Ready node/node01 --timeout=120s
kubectl run success --image=nginx:1-alpine
kubectl wait --for=condition=Ready pod/success --timeout=120s
kubectl get pod success -o wide
```

Expected: node01 Ready within a minute, then `success` Running on
node01 (controlplane is tainted, so the scheduler picks node01
without any help). A running pod on the node is the end-to-end
proof the kubelet is really working, not just "active".

## Step 7: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green: kubelet active, node01 Ready, pod
`success` running on node01.

## What to remember for the exam

- NotReady node triage, in order: `systemctl status kubelet`,
  `journalctl -u kubelet | tail`, `systemctl cat kubelet`. kubectl
  cannot see inside a dead kubelet.
- status=203/EXEC = systemd cannot execute the binary: compare the
  ExecStart path with `which kubelet`.
- The ExecStart override lives in the `10-kubeadm.conf` drop-in
  (`/usr/lib/systemd/system/kubelet.service.d/` or
  `/etc/systemd/system/kubelet.service.d/`), not the base unit.
- After ANY unit-file edit: `systemctl daemon-reload` BEFORE
  `systemctl restart`, or you restart the cached old config.
- Finish with a real pod on the node; `is-active` alone does not
  prove the kubelet registered and can run workloads.
