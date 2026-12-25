# Q1 walkthrough: Deployments create no Pods

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A Deployment is only a RECORD in etcd until a controller acts on it.
The apiserver stores it, the CONTROLLER-MANAGER runs the deployment
and replicaset controllers that create the ReplicaSet and the Pods,
and the scheduler only places Pods that already exist. So the symptom
tells you the layer: Deployment with ZERO ReplicaSets means the
controller-manager is dead, Pods stuck Pending would mean the
scheduler. The controller-manager is a static pod, so its manifest
lives in `/etc/kubernetes/manifests/` on the control plane node and
the kubelet restarts it on every file save.

## Step 1: confirm the symptom precisely

```bash
kubectl -n project-factory get deploy,rs,pods
```

Expected: `conveyor` shows `0/2`, and there is NO ReplicaSet and NO
Pod at all. That absence is the diagnosis: nothing ever acted on the
Deployment. kubectl works, so the apiserver is fine; no Pods exist,
so the scheduler is irrelevant. The replicaset controller lives in
the controller-manager, so look there next.

## Step 2: find the sick control plane component

```bash
kubectl -n kube-system get pods | grep controller
```

Expected: `kube-controller-manager-controlplane` in
`CrashLoopBackOff`. Record the answer file now, the task asks for the
component name:

```bash
echo "kube-controller-manager" > /opt/course/1/component.txt
```

## Step 3: read why it crashes

```bash
kubectl -n kube-system logs kube-controller-manager-controlplane | tail
```

Expected, at the end of the log:

```
stat /etc/kubernetes/controller-manager-prod.conf: no such file or directory
```

The binary is told to load a kubeconfig that does not exist. The real
file in `/etc/kubernetes/` is `controller-manager.conf`. Flags come
from the static pod manifest, so open that next.

## Step 4: find EVERY bad flag in the manifest

```bash
grep conf /etc/kubernetes/manifests/kube-controller-manager.yaml
```

Expected: THREE flags carry the bad path, `--kubeconfig`,
`--authentication-kubeconfig` and `--authorization-kubeconfig`. This
is the planted trap: fix only one and the pod keeps crashing on the
next flag. A global sed catches them all:

```bash
sed -i 's|/etc/kubernetes/controller-manager-prod.conf|/etc/kubernetes/controller-manager.conf|g' \
  /etc/kubernetes/manifests/kube-controller-manager.yaml
```

Saving a file in `/etc/kubernetes/manifests/` is the restart; the
kubelet watches the directory and recreates the static pod.

## Step 5: wait for the controller-manager to come back

```bash
kubectl -n kube-system get pods | grep kube-controller-manager
```

Repeat until it shows `1/1 Running` (give it up to a minute; the
kubelet sync plus backoff takes a moment). Once the controllers run,
they read the stored Deployment and catch up on their own; you do NOT
touch `conveyor`, which matters because the task forbids recreating
it.

## Step 6: prove it

```bash
kubectl -n project-factory rollout status deploy/conveyor --timeout=120s
kubectl -n project-factory get deploy,rs,pods
bash lab.sh verify
```

Expected: a ReplicaSet appears, two Pods go Running, the Deployment
reports 2/2, and verify is green.

## What to remember for the exam

- Map the symptom to the layer: Deployment with no ReplicaSet means
  controller-manager; Pods that exist but stay Pending means
  scheduler; kubectl itself failing means apiserver.
- Static pod manifests live in `/etc/kubernetes/manifests/`; editing
  the file IS the restart, no systemctl needed.
- When a log names a missing file path, grep the whole manifest for
  that path: the same wrong value often appears in several flags, and
  fixing only one keeps the crash loop alive.
- Never recreate workload objects when the task says fix in place;
  controllers reconcile stored objects automatically once healthy.
