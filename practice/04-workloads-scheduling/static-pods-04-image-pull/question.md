# Scenario 04: Static pod stuck pulling its image

**Domain:** static-pods | **Difficulty:** Easy-Medium | **Time:** ~6 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (pull failure confirmed). Start your timer!`

## Task

The static pod `proxy-static` appears in kubectl but never reaches
Running. The intended image is nginx, minor version 1.27.

Diagnose and fix so the pod runs the correct image.

## Acceptance criteria

- [ ] pod `proxy-static-<node>` Running
- [ ] image exactly `nginx:1.27`

## Hints

<details><summary>Hint 1</summary>
Pod is visible, so: `k describe po proxy-static-<node>`: the
Events section shows Failed pulls and the exact image string it
tried. Read the tag CAREFULLY against what the task says.
</details>

<details><summary>Hint 2</summary>
Fix the image in /etc/kubernetes/manifests/proxy-static.yaml and
save; the kubelet re-pulls on its own. ErrImagePull vs
ImagePullBackOff is only timing: same cause, backoff kicks in
after a few failures.
</details>
