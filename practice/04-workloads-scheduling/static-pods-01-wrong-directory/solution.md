# Scenario 01 walkthrough: the static pod that never appeared

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A static pod has no controller and no scheduler; the kubelet itself
creates it from a YAML file sitting in ONE directory, the
`staticPodPath` from `/var/lib/kubelet/config.yaml` (normally
`/etc/kubernetes/manifests`). A manifest placed anywhere else is
not broken, it is INVISIBLE: no pod, no event, no journal error,
because the kubelet never read it. So "no pod AND no errors
anywhere" is itself the signature. The diagnosis is two lookups:
where does the kubelet watch, and where is the file actually
sitting. The fix is a `mv`, nothing more.

## Step 1: confirm the symptom precisely

```bash
kubectl get po
journalctl -u kubelet --no-pager | grep -i web-static
```

Expected: no `web-static` pod, and the kubelet journal is SILENT
about it. A rejected manifest would at least leave a parse error in
the journal (that is scenario 02). Total silence means the kubelet
never saw the file, which turns the question into "where is the
file versus where does the kubelet look".

## Step 2: find where the kubelet looks

```bash
grep staticPodPath /var/lib/kubelet/config.yaml
```

Expected:

```
staticPodPath: /etc/kubernetes/manifests
```

Never assume the path; one grep confirms it and takes five
seconds. This is the only directory whose contents become pods.

## Step 3: find where the file actually is

```bash
find /etc /root -name 'web-static.yaml' 2>/dev/null
```

Expected:

```
/etc/kubernetes/manifest/web-static.yaml
```

Root cause found: the teammate dropped it in
`/etc/kubernetes/manifest/` (no trailing `s`), a near-miss
directory the kubelet never reads. The content is fine; only the
location is wrong, which matches the task's constraint of not
touching the file content.

## Step 4: move the file into the watched directory

```bash
sudo mv /etc/kubernetes/manifest/web-static.yaml /etc/kubernetes/manifests/
```

`mv`, not `cp`: the acceptance criteria require no copy left in
the wrong location, and a stray duplicate is exactly the kind of
leftover a grader checks. No kubelet restart, no systemctl, no
kubectl apply; the kubelet rescans the directory every few
seconds and creates the pod on its own.

## Step 5: watch the mirror pod appear

```bash
sleep 8
kubectl get po "web-static-$(hostname)"
```

Expected: `web-static-controlplane   1/1   Running`. The node name
suffix is how you recognize a static pod in kubectl: what you see
is a read-only MIRROR pod the kubelet posts to the apiserver, named
`<manifest pod name>-<node name>`.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: pod Running, manifest checksum unchanged, no
copy left behind in the wrong directory.

## What to remember for the exam

- Static pod invisible with zero errors = the file is OUTSIDE
  staticPodPath. Rejected manifests leave journal errors; unseen
  manifests leave nothing.
- Always confirm the path with
  `grep staticPodPath /var/lib/kubelet/config.yaml` instead of
  assuming `/etc/kubernetes/manifests`.
- `manifest` vs `manifests` is a deliberate exam-style near-miss;
  read paths character by character.
- Fix by moving the file; the kubelet picks it up within seconds,
  no restarts needed. Use `mv` so no duplicate lingers.
- Mirror pods are named `<name>-<node>` and cannot be managed via
  kubectl; the file is the API.
