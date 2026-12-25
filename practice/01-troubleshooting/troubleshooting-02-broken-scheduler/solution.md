# Scenario 02 walkthrough: pods stuck Pending, no events

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Pending has two very different flavors, and the EVENTS tell them
apart. Pending WITH FailedScheduling events means the scheduler is
alive but cannot satisfy the pod (taints, resources, affinity).
Pending with NO events at all means nothing even tried: the
scheduler itself is down. The scheduler runs as a STATIC pod on the
control plane, so when it breaks, kubectl cannot repair it; the fix
surface is `/etc/kubernetes/manifests/kube-scheduler.yaml`, and the
kubelet restarts it on save. A crash-looping control plane pod is
diagnosed like any other pod: describe it and read the error.

## Step 1: confirm the symptom precisely

```bash
kubectl get po -l app=sched-test
kubectl describe po <one-sched-test-pod> | tail -10
```

Expected: both pods Pending, and the Events section shows `<none>`.
No FailedScheduling, no nothing. That silence is the diagnosis: no
component is even looking at these pods, so suspect the scheduler
itself, not the pods.

## Step 2: check the scheduler in kube-system

```bash
kubectl get po -n kube-system | grep sched
```

Expected:

```
kube-scheduler-controlplane   0/1   CrashLoopBackOff
```

Confirmed: the scheduler is down. It is visible in kubectl (the
kubelet posts a mirror pod even for broken static pods), so the
normal pod toolkit applies next.

## Step 3: read why it crashes

```bash
kubectl describe po kube-scheduler-controlplane -n kube-system | grep -A5 'Last State\|Message'
```

Expected, in the container state or message:

```
exec: "kube-schedulerr": executable file not found in $PATH
```

Root cause found: the manifest's command invokes a binary with a
typo, `kube-schedulerr`. Nothing is wrong with the cluster beyond
one letter in one file.

## Step 4: fix the static pod manifest

```bash
sudo sed -i 's|- kube-schedulerr$|- kube-scheduler|' /etc/kubernetes/manifests/kube-scheduler.yaml
```

The scheduler is a static pod, so `kubectl edit` is useless; the
manifest on the control plane node is the API. The sed anchors on
the exact wrong command item and restores the real binary name.
Saving the file is the deploy: the kubelet notices the change and
recreates the container.

## Step 5: watch the scheduler return and drain the backlog

```bash
sleep 20
kubectl get po -n kube-system | grep scheduler
kubectl rollout status deploy/sched-test --timeout=120s
```

Expected: `kube-scheduler-controlplane 1/1 Running`, then the
deployment reports 2/2. The Pending pods need NO touching: they sit
in the scheduling queue, and the moment a scheduler exists it
assigns them. This is why the constraint forbade setting nodeName;
bypassing the scheduler would mask whether it actually recovered.

## Step 6: prove it

```bash
kubectl get po -l app=sched-test -o wide
bash lab.sh verify
```

Expected: both pods Running with node names assigned by the
scheduler, verify all green.

## What to remember for the exam

- Pending WITH events = scheduling constraints; Pending with NO
  events = the scheduler is down. Read the events before anything
  else.
- Control plane components are static pods; check
  `kubectl get po -n kube-system`, diagnose with describe, fix in
  /etc/kubernetes/manifests/.
- "executable file not found" in a control plane pod almost always
  means a typo in the manifest's command array.
- Saving the manifest IS the restart; give the kubelet ~20 seconds
  before concluding the fix failed.
- Never hand-set nodeName to unstick Pending pods in a
  scheduler-outage task; the queue drains itself once the scheduler
  is back.
