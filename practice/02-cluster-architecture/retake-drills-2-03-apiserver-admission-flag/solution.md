# Drill 2-3 walkthrough: flip an apiserver flag and live

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

The kube-apiserver is a STATIC pod: the kubelet runs it straight
from `/etc/kubernetes/manifests/kube-apiserver.yaml` and restarts it
whenever that file changes. Three consequences drive this drill:

1. Editing the manifest IS the restart; there is no `kubectl rollout`
   for static pods, and kubectl itself goes dark for 20-60 seconds
   while the pod comes back. That silence is normal.
2. If the apiserver does not come back, kubectl is useless; your
   debugging channel is the container runtime: `crictl ps -a` and
   `crictl logs`.
3. `--enable-admission-plugins` is ONE comma-separated value. The
   trap is overwriting it: writing only `NamespaceAutoProvision`
   would silently DISABLE `NodeRestriction`. Always extend, never
   replace.

## Step 1: back up the manifest first

```bash
cp /etc/kubernetes/manifests/kube-apiserver.yaml /tmp/kube-apiserver.my-backup.yaml
```

Your own rollback. If the edit kills the apiserver with a typo, you
copy this back and the kubelet revives it. Make this muscle memory
before ANY control-plane manifest edit.

## Step 2: extend the admission flag

```bash
sed -i 's/--enable-admission-plugins=NodeRestriction/--enable-admission-plugins=NodeRestriction,NamespaceAutoProvision/' \
  /etc/kubernetes/manifests/kube-apiserver.yaml
```

(Or `vi` and append `,NamespaceAutoProvision` to the existing flag.)
NodeRestriction stays; the new plugin rides beside it on the same
flag. Saving the file makes the kubelet kill and recreate the pod.

## Step 3: wait for the apiserver to come back

```bash
kubectl get --raw /readyz
```

Expected: errors or hangs for up to a minute, then `ok`. Loop it
patiently. If it is still dead after ~90 seconds, do NOT panic-edit
the manifest again; go runtime-side:

```bash
crictl ps -a | grep kube-apiserver     # exited/crash-looping container
crictl logs <container-id>             # prints the exact bad-flag error
```

A flag typo shows up here as a clean one-line error. Fix the
manifest (or restore the backup); the kubelet retries automatically.

## Step 4: prove the plugin works

The whole point of `NamespaceAutoProvision`: create a workload in a
namespace that does not exist, WITHOUT `kubectl create ns` anywhere.

```bash
kubectl create deployment auto-web --image=nginx:1.27 --replicas=1 -n auto-team
kubectl rollout status deploy/auto-web -n auto-team --timeout=120s
```

Expected: the create succeeds instead of failing with
`namespaces "auto-team" not found`, and the rollout goes ready.
Without the plugin, that first command is rejected; its success IS
the proof the admission chain changed.

## Step 5: confirm the namespace appeared by itself

```bash
kubectl get ns auto-team
```

Expected: `auto-team   Active`. The admission plugin created it the
moment the deployment referenced it.

## Step 6: prove it

```bash
kubectl get --raw /readyz     # ok
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- Static pod manifests live in `/etc/kubernetes/manifests/`; saving
  the file restarts the pod. kubectl dark for 20-60s is expected.
- `cp` the manifest to /tmp BEFORE editing; it is your only rollback
  when the apiserver will not start.
- When kubectl is dead, `crictl ps -a | grep apiserver` plus
  `crictl logs <id>` is the debugging path; a crash-looping container
  means your typo.
- `--enable-admission-plugins` is one comma-separated list: extend
  it, never replace it, or you drop NodeRestriction.
- `kubectl get --raw /readyz` returning `ok` is the cleanest "the
  apiserver is healthy again" check.
