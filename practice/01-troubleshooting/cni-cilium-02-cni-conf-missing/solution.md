# Scenario 02 walkthrough: New pods stuck, node drifting NotReady

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

When containerd creates a pod sandbox it reads `/etc/cni/net.d/` to
find out how to wire the network. If that directory is empty, every
NEW sandbox fails (`FailedCreatePodSandBox`), while EXISTING pods
keep running because their networking was wired long ago. The
kubelet notices the runtime reporting "network not ready" and flips
the node NotReady. Crucially, the Cilium PODS can be perfectly
healthy through all of this: the fault is a missing node-local file,
not a broken agent. The cilium agent rewrites its CNI conf on
startup, so restarting the agent pod on the affected node is the
generic repair. containerd rechecks the directory about once a
minute, so recovery is not instant.

## Step 1: read the pod's events

```bash
kubectl describe po victim -n cnifix
```

Expected: `FailedCreatePodSandBox: ... no CNI configuration file in
/etc/cni/net.d`. That wording is containerd speaking: it cannot
build a network for the sandbox. The pod is innocent; look at the
node next.

## Step 2: read the node's condition for the same story

```bash
kubectl describe node $(hostname) | grep -A2 Ready
```

Expected: `container runtime network not ready ... cni plugin not
initialized`. Pod events and node conditions pointing at the same
thing means one root cause: the node's CNI config. Confirm directly:

```bash
ls /etc/cni/net.d/
```

Expected: empty. Meanwhile `kubectl get po -n kube-system -l
k8s-app=cilium` shows the agent Running, which rules out
reinstalling anything (and the task forbids it anyway).

## Step 3: restart the cilium agent on this node

The agent writes its CNI conf at startup, so bouncing it recreates
the file:

```bash
kubectl -n kube-system delete po -l k8s-app=cilium \
  --field-selector spec.nodeName="$(hostname)" --wait=false
kubectl -n kube-system rollout status ds/cilium --timeout=180s
ls /etc/cni/net.d/
```

Expected: the DaemonSet replaces the pod, and the conflist file is
back in /etc/cni/net.d. Deleting a DaemonSet POD is not deleting
Cilium: the DS controller recreates it immediately, so the "do not
reinstall or delete them" constraint is respected.

Repair B, if you had found the backup first:
`sudo cp /tmp/.cni-backup/* /etc/cni/net.d/`. Same end state; the
agent restart is the generic fix when no copy exists.

## Step 4: wait out containerd's recheck

```bash
for i in $(seq 1 24); do
  R=$(kubectl get po victim -n cnifix -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null || true)
  [ "$R" = "true" ] && break
  sleep 5
done
kubectl get node "$(hostname)"
kubectl get po victim -n cnifix
```

Expected: within about a minute containerd re-reads the directory,
reports the network ready, the node flips Ready, the stuck sandbox
finally gets created, and victim goes Running. Nothing you run makes
this instant; knowing the ~1 minute recheck stops you from "fixing"
things that are already fixed.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: node Ready, cilium conf present in /etc/cni/net.d, victim
Running and ready, cilium DaemonSet still healthy.

## What to remember for the exam

- `FailedCreatePodSandBox` mentioning CNI + "cni plugin not
  initialized" on the node = check `/etc/cni/net.d/` before touching
  any pods.
- Old pods running while all new pods hang is the signature of a
  node-local CNI config problem, not a CNI agent outage.
- The CNI agent rewrites its conf on startup: restarting the agent
  pod on THAT node (label + `--field-selector spec.nodeName=...`) is
  the repair.
- Deleting a DaemonSet pod is safe and temporary; the controller
  recreates it. That is not "deleting the CNI".
- Recovery lags the fix by up to a minute (containerd's recheck).
  Wait before re-diagnosing.
