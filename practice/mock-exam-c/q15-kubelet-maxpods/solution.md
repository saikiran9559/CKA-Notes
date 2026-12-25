# Q15 walkthrough: reconfigure the kubelet, maxPods on node01

`solution.sh` runs the fix end to end; this file explains each step
and WHY the config file, not flags, is the mechanism.

## The mental model first

On kubeadm nodes the kubelet reads its configuration from a FILE:
`/var/lib/kubelet/config.yaml`, a `KubeletConfiguration` object
passed via `--config`. Three facts drive this task:

1. `maxPods` defaults to 110 and is usually ABSENT from the file, so
   "change maxPods" really means "add the line", not edit it.
2. Config file changes take effect on `systemctl restart kubelet`.
   `daemon-reload` is NOT involved: that command only reloads changed
   systemd UNIT files, and we touched neither the unit nor its drop-ins.
3. The node advertises the result: after the restart, the kubelet
   re-reports `.status.capacity.pods` (and allocatable) to the API,
   so the proof is readable with kubectl from the controlplane.

## Step 1: record the current capacity from the API

```bash
kubectl get node node01 -o jsonpath='{.status.capacity.pods}' \
  > /opt/course/15/old-max-pods.txt
cat /opt/course/15/old-max-pods.txt; echo
```

Expected: `110`, the compiled-in default. The task says to take the
value from the NODE OBJECT, not from the file (where it likely does
not exist); `.status.capacity.pods` is what the kubelet currently
advertises. Record it BEFORE changing anything or the old value is
gone.

## Step 2: set maxPods in the config file on node01

```bash
ssh -o StrictHostKeyChecking=no node01 'grep -q "^maxPods:" /var/lib/kubelet/config.yaml \
  && sed -i "s/^maxPods:.*/maxPods: 40/" /var/lib/kubelet/config.yaml \
  || echo "maxPods: 40" >> /var/lib/kubelet/config.yaml'
```

The grep-or-append pattern handles both cases safely: if a
`maxPods:` line exists, rewrite it; if not (the normal case), append
`maxPods: 40`. It is a TOP-LEVEL field of KubeletConfiguration, so
appending at the end of the file is valid YAML. Doing this via a CLI
flag instead would be wrong twice: the task forbids it, and kubeadm
setups expect kubelet tuning in this file.

## Step 3: restart the kubelet and confirm it survived

```bash
ssh -o StrictHostKeyChecking=no node01 'systemctl restart kubelet && systemctl is-active kubelet'
```

Expected: `active`. The restart makes the kubelet re-read
config.yaml. The `is-active` check matters: a YAML typo in the config
file crash-loops the kubelet, and you want to catch that NOW with
`journalctl -u kubelet` rather than wonder later why the node went
NotReady.

## Step 4: wait for the node to re-advertise its capacity

```bash
echo "waiting for node01 to report 40..."
for i in $(seq 1 20); do
  [ "$(kubectl get node node01 -o jsonpath='{.status.capacity.pods}')" = "40" ] && break
  sleep 3
done
kubectl get node node01 -o jsonpath='capacity: {.status.capacity.pods}, allocatable: {.status.allocatable.pods}{"\n"}'
```

Expected within ~30s: `capacity: 40, allocatable: 40`. The kubelet
pushes node status on its sync loop, so the API value flips shortly
after the restart, not instantly. Both capacity and allocatable
reflect maxPods; the scheduler reads allocatable when deciding
whether node01 can take another pod.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: old value saved, `maxPods: 40` present in
`/var/lib/kubelet/config.yaml` on node01, kubelet active, node Ready
and reporting 40.

## What to remember for the exam

- Kubelet tuning on kubeadm nodes lives in
  `/var/lib/kubelet/config.yaml` (KubeletConfiguration); edit the
  file ON the node it concerns, then `systemctl restart kubelet`.
- `daemon-reload` is only for changed systemd unit files; a config
  file re-read needs just a restart.
- Defaults like maxPods 110 are usually not written in the file;
  be ready to ADD the line, and know it is top-level.
- Always verify twice: `systemctl is-active kubelet` on the node,
  then `.status.capacity.pods` from the API.
- Read "current value" tasks from the live object
  (`kubectl get node -o jsonpath=...`), and save it before touching
  anything.
