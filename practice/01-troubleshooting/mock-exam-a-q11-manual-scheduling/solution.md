# Q11 walkthrough: kill the scheduler, schedule manually, revive it

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

The kube-scheduler does exactly one thing: it watches for pods with
an empty `spec.nodeName` and fills that field in (via the binding
API). Everything else, taints, affinity, resources, is just input to
THAT decision. Three consequences drive this question:

1. Stop the scheduler and new pods simply stay Pending forever with
   `NODE <none>`; nothing is broken, nobody is assigning nodes.
2. Set `nodeName` yourself and the pod runs WITHOUT the scheduler,
   and without tolerations: taint checks happen at scheduling time,
   and you skipped scheduling. That asymmetry is the whole lesson.
3. The scheduler is a static pod, so "stop it restartably" means
   moving its manifest out of `/etc/kubernetes/manifests/`.

## Step 1: stop the scheduler by moving its manifest

```bash
mv /etc/kubernetes/manifests/kube-scheduler.yaml /etc/kubernetes/kube-scheduler.yaml
```

Expected: within a few seconds the kube-scheduler pod disappears
from `kubectl -n kube-system get pod` (watch with `crictl ps` on
the node). Moving the file ONE level up keeps it recoverable; that
satisfies "in a way that lets you start it again". Deleting the
mirror pod via kubectl would NOT work, the kubelet recreates it.

## Step 2: create a pod and watch it stay Pending

```bash
kubectl run manual-schedule --image=httpd:2-alpine
kubectl get pod manual-schedule -o wide
```

Expected: `STATUS Pending`, `NODE <none>`. The pod object exists in
etcd, containers are not started anywhere, because `spec.nodeName`
is empty and nobody is filling it in. This confirms the scheduler
is really down and hands you the pod you now have to place.

## Step 3: be the scheduler: set nodeName by re-creating the pod

`nodeName` is immutable on a live pod, so dump, edit, delete,
re-create:

```bash
CP=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
kubectl get pod manual-schedule -o yaml > /tmp/q11-pod.yaml
kubectl delete pod manual-schedule --force --grace-period=0
sed -i "/^spec:/a\\  nodeName: ${CP}" /tmp/q11-pod.yaml
kubectl create -f /tmp/q11-pod.yaml
kubectl wait --for=condition=Ready pod/manual-schedule --timeout=120s
kubectl get pod manual-schedule -o wide
```

Expected: `NODE controlplane`, Running. In the exam you would open
the YAML in vim and add `nodeName: controlplane` as the first line
under `spec:`; the sed does the same thing. Do NOT add a
toleration: with `nodeName` preset the kubelet starts the pod
directly and the control-plane taint is never evaluated. Adding one
would violate the task's explicit "do NOT add any tolerations".

## Step 4: revive the scheduler

```bash
mv /etc/kubernetes/kube-scheduler.yaml /etc/kubernetes/manifests/kube-scheduler.yaml
kubectl -n kube-system get pod | grep kube-scheduler
```

Expected: the kubelet notices the file and the kube-scheduler pod
returns to Running within ~30s. Nothing else to do: static pods
start themselves when the manifest reappears.

## Step 5: prove the scheduler works with a second pod

```bash
kubectl run manual-schedule2 --image=httpd:2-alpine
kubectl wait --for=condition=Ready pod/manual-schedule2 --timeout=120s
kubectl get pods -o wide | grep manual-schedule
```

Expected: `manual-schedule2` lands on `node01` on its own. Why
node01 and not controlplane: this time the real scheduler decides,
it DOES respect the control-plane NoSchedule taint, and the pod has
no toleration. The contrast between the two pods is the proof the
cluster is back to normal.

## Step 6: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green, including "manual-schedule on
controlplane without toleration" and "manual-schedule2 on node01".

## What to remember for the exam

- To stop a control-plane component restartably: `mv` its manifest
  out of `/etc/kubernetes/manifests/`; `mv` it back to restart.
  Never delete the mirror pod, the kubelet recreates it instantly.
- The scheduler only sets `spec.nodeName`. A preset `nodeName`
  bypasses the scheduler AND its taint checks, so no toleration is
  needed; a toleration is only consulted at scheduling time.
- `nodeName` is immutable: dump YAML, edit, `delete --force
  --grace-period=0`, `create` again.
- Pending pod with `NODE <none>` and no events about failed
  scheduling = check whether the scheduler is running at all.
- `watch crictl ps` on the node is the fastest way to see static
  pods go down and come back.
