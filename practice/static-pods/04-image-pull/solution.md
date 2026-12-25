# Scenario 04 walkthrough: static pod stuck pulling its image

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

ErrImagePull and ImagePullBackOff are the SAME failure at different
moments: the pull fails, and after a few attempts the kubelet
starts backing off between retries. The cause is almost always in
the image STRING: a typo, a nonexistent tag, or a wrong registry,
and the pod's Events quote the exact string the kubelet tried. The
diagnosis is therefore one describe plus one careful comparison
against what the task dictated. Because this is a static pod, the
fix goes into the manifest file, and the kubelet re-pulls on its
own after the save.

## Step 1: confirm the symptom precisely

```bash
kubectl get po
```

Expected: `proxy-static-<node>` in ErrImagePull or
ImagePullBackOff, never reaching Running. The pod is visible, so
the manifest parsed fine and sits in the right place; the container
simply cannot get its image.

## Step 2: read the Events for the exact image string

```bash
kubectl describe po "proxy-static-$(hostname)"
```

Expected, in Events:

```
Failed to pull image "nginx:1.27-nonexistent": ... not found
```

The events QUOTE the exact string the kubelet tried. Compare it
character by character against the task: the task says nginx,
minor version 1.27, so the correct image is `nginx:1.27` and the
`-nonexistent` suffix is the bug. Root cause found; no need to
check registries, credentials, or the network when the tag itself
does not exist.

## Step 3: fix the image in the manifest file

```bash
sudo sed -i 's|image: nginx:1.27-nonexistent.*|image: nginx:1.27|' \
  /etc/kubernetes/manifests/proxy-static.yaml
```

The manifest file is the fix surface for a static pod; kubectl
cannot patch a mirror pod. The replacement is exactly `nginx:1.27`
because the acceptance criteria grade the image string verbatim;
`nginx:1.27.1` or `nginx:latest` would run but fail the check.

## Step 4: let the kubelet re-pull

```bash
sleep 15
kubectl get po "proxy-static-$(hostname)"
```

Expected: `1/1 Running`. On a file change the kubelet recreates
the container and pulls the new image immediately; the old backoff
timer belongs to the OLD container spec and does not delay the new
one. The pull itself can take a few seconds, hence the wait.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: pod Running with image exactly `nginx:1.27`.

## What to remember for the exam

- ErrImagePull vs ImagePullBackOff is only timing; same cause,
  the backoff just means several attempts already failed.
- The pod's Events quote the exact image string tried; read it
  against the task text character by character before touching
  anything else.
- Image pull problems rank by likelihood: bad tag or typo first,
  then private-registry credentials, then network. The error text
  ("not found" vs "unauthorized") tells you which.
- Static pod fixes go in /etc/kubernetes/manifests/<file>.yaml;
  saving the file is the deploy, the kubelet handles the rest.
- Graders compare image strings verbatim: write the tag the task
  dictated, not a newer one that "also works".
