# Scenario 03 walkthrough: node NotReady, kubelet crash-looping

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

NotReady means the node's kubelet stopped posting status, and the
repair always happens ON THE NODE, over ssh, with systemd tools.
The easy variant is a kubelet that is merely stopped: start it,
done. The harder variant drilled here: `systemctl status` shows
`activating (auto-restart)`, meaning systemd keeps restarting a
kubelet that keeps dying, so there IS an error message to read, and
it lives in `journalctl -u kubelet`. Config-load errors name the
exact offending file or path; the named path is the fix surface.
Fix the config, restart the kubelet, and the node reports Ready on
its own.

## Step 1: confirm the symptom from the control plane

```bash
kubectl get nodes
kubectl describe node <worker> | grep -A5 Conditions
```

Expected: the worker `NotReady`, and in the conditions
`Ready Unknown` with "Kubelet stopped posting node status". The
apiserver has simply stopped hearing from that kubelet; everything
else about the diagnosis happens on the worker itself.

## Step 2: ssh in and ask systemd

```bash
ssh <worker>
systemctl status kubelet
```

Expected:

```
Active: activating (auto-restart) ...
```

Not "inactive (dead)": `activating (auto-restart)` means the
kubelet STARTS and then CRASHES, over and over. A plain
`systemctl start kubelet` cannot fix this; something it reads at
startup is broken, and the crash reason is in the journal.

## Step 3: read the journal for the crash reason

```bash
journalctl -u kubelet --no-pager | tail -30
```

Expected, among the last lines:

```
failed to load Kubelet config ... /etc/kubernetes/pki/ca-wrong.crt: no such file or directory
```

Root cause found: the kubelet config references a CA file that does
not exist. The error names the path, so verify both sides: the
config line and the real files.

```bash
grep clientCAFile /var/lib/kubelet/config.yaml   # -> ca-wrong.crt
ls /etc/kubernetes/pki/                          # -> ca.crt exists
```

## Step 4: fix the path and restart the kubelet

solution.sh does this over ssh in one block (it reads the worker
name recorded at setup from /tmp/.broken-kubelet-node):

```bash
ssh -o StrictHostKeyChecking=no "$WORKER" '
  sed -i "s|clientCAFile: .*|clientCAFile: /etc/kubernetes/pki/ca.crt|" /var/lib/kubelet/config.yaml
  systemctl restart kubelet
  systemctl is-active kubelet
'
```

Expected: `active`. The sed points `clientCAFile` at the real
`/etc/kubernetes/pki/ca.crt`; the restart makes the kubelet reload
the config. `systemctl is-active` right after the restart is the
cheap on-node proof that the crash loop is over; if it still said
`activating`, you would go straight back to the journal.

## Step 5: watch the node report Ready

```bash
kubectl get nodes
```

Expected: the worker flips to `Ready` within roughly 30 seconds of
the kubelet stabilizing (solution.sh polls this in a loop). Nothing
on the control plane needs touching; a healthy kubelet re-registers
its status by itself.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: node Ready, kubelet active and not restarting,
and the fix was a config repair, not a reinstall.

## What to remember for the exam

- NotReady drill: `kubectl describe node` from the control plane,
  then ssh to the node; `systemctl status kubelet` then
  `journalctl -u kubelet | tail -30`.
- `inactive (dead)` = just start it; `activating (auto-restart)` =
  crash loop, the journal HAS the reason, read it before touching
  anything.
- Config-load errors name the offending path; diff the config value
  against what actually exists on disk (here clientCAFile vs
  /etc/kubernetes/pki/).
- The kubelet config lives at /var/lib/kubelet/config.yaml; after
  editing, `systemctl restart kubelet` and confirm with
  `systemctl is-active kubelet`.
- Give the node up to ~30 seconds to flip to Ready; do not start
  "fixing" more things while the status propagates.
