# Q2 walkthrough: node01 NotReady, kubelet is fine

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

The node stack is layered: kubelet (the agent) talks over the CRI
socket to containerd (the runtime) which actually runs containers. A
NotReady node does NOT automatically mean the kubelet is down; the
kubelet can be perfectly active while reporting the node NotReady
because the layer BELOW it is dead. The kubelet's own journal is
where it complains about its runtime, so when `systemctl status
kubelet` says active, the next stop is `journalctl -u kubelet`, not a
kubelet restart. And "survive a reboot" always translates to
systemctl ENABLE, not just start.

## Step 1: confirm the symptom

```bash
kubectl get nodes
```

Expected: `node01 NotReady`. Everything else about the cluster works,
so the fault is on that node. SSH in.

## Step 2: rule out the usual suspect

```bash
ssh node01
systemctl status kubelet
```

Expected: `active (running)`. This kills the reflex fix (restart
kubelet) immediately. An active kubelet that still reports NotReady
means the kubelet itself is unhappy about something underneath it, so
read what IT says.

## Step 3: read the kubelet's own logs

```bash
journalctl -u kubelet | tail -20
```

Expected: repeated CRI errors like:

```
failed to connect: ... /run/containerd/containerd.sock: connect: connection refused
... container runtime is down
```

The kubelet cannot reach the containerd socket. Cross-check from the
runtime side:

```bash
crictl ps
```

Expected: the same connection refused on the same socket. Nobody is
listening, so check the service that should be.

## Step 4: confirm the root cause

```bash
systemctl status containerd
```

Expected: `inactive (dead)`, and the unit is DISABLED. That is both
halves of the task in one output: it is down now, and it would stay
down after a reboot. Record the answer file (on the controlplane,
where /opt/course lives):

```bash
echo "containerd" > /opt/course/2/failing-service.txt
```

## Step 5: fix it now AND for reboots

On node01:

```bash
systemctl enable --now containerd
systemctl is-active containerd     # active
systemctl is-enabled containerd    # enabled
exit
```

`enable --now` does start plus enable in one command. Starting alone
would pass today and fail the reboot requirement; checking both
`is-active` and `is-enabled` proves both halves.

## Step 6: wait for the node and prove it with a Pod

```bash
kubectl wait --for=condition=Ready node/node01 --timeout=180s
kubectl run runtime-check --image=nginx:1-alpine
kubectl wait --for=condition=Ready pod/runtime-check --timeout=120s
kubectl get pod runtime-check -o wide
```

Expected: node01 flips to Ready within about 30 seconds of the
runtime coming up, and `runtime-check` lands Running on node01 (the
control plane is tainted, so the only schedulable node is node01).

## Step 7: prove it

```bash
bash lab.sh verify
```

## What to remember for the exam

- NotReady with an ACTIVE kubelet means look one layer down: the
  container runtime. `journalctl -u kubelet` names the dead socket.
- `crictl ps` failing on the node is the fastest runtime health
  check; it uses the same CRI socket the kubelet does.
- "Must survive a reboot" is exam code for `systemctl enable`; use
  `enable --now` to start and enable in one shot, verify with
  `is-active` and `is-enabled`.
- Prove node recovery with a real Pod, not just the Ready condition;
  a scheduled, Running pod shows the full kubelet to runtime path
  works again.
