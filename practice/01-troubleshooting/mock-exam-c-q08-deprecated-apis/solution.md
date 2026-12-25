# Q8 walkthrough: the manifest from 2018

`solution.sh` runs the fix end to end; this file explains each step
and WHY each apiserver error dictates the next edit.

## The mental model first

Old manifests fail for exactly two kinds of reasons: the apiVersion
no longer exists, or the new apiVersion requires fields the old one
did not. Deployments lived in `extensions/v1beta1` and `apps/v1beta*`
until Kubernetes 1.16 removed them; today only `apps/v1` serves them.
And `apps/v1` made `spec.selector` MANDATORY (and immutable), where
the old API defaulted it from the template labels. The method is not
to memorize this: it is to apply the file, read the literal error,
fix exactly that, and apply again. The apiserver tells you each
problem in order. Minimal-change discipline matters because the
grader re-applies the file and compares intent (name, namespace,
replicas, labels, image, ports) against the original.

## Step 1: apply and read the first error

```bash
kubectl apply -f /opt/course/8/legacy-app.yaml
```

Expected:

```
no matches for kind "Deployment" in version "extensions/v1beta1"
```

The error is literal: this cluster has no `extensions/v1beta1`
Deployment. The kind is fine, the group/version is gone. So the first
and only edit this error justifies is the apiVersion line.

## Step 2: fix the apiVersion in place

```bash
sed -i 's|apiVersion: extensions/v1beta1|apiVersion: apps/v1|' /opt/course/8/legacy-app.yaml
```

Editing the file itself (not a copy) is required: the verify step
re-applies `legacy-app.yaml`, so the fix must live in the file. If
you forget the modern group, `kubectl explain deployment --api-version=apps/v1 | head`
or a `kubectl create deploy x --image=y --dry-run=client -o yaml`
skeleton gives you the current schema to compare against.

## Step 3: apply again, read the second error

```bash
kubectl apply -f /opt/course/8/legacy-app.yaml
```

Expected:

```
error validating data: ValidationError(Deployment.spec):
missing required field "selector" ...
```

(or server-side: `spec.selector: Required value`). The old API
defaulted the selector from the pod template labels; `apps/v1`
requires you to write it out, and it must match the template labels
exactly or the apply fails with a different error
(`selector does not match template labels`).

## Step 4: insert the required selector

```bash
grep -q 'selector:' /opt/course/8/legacy-app.yaml || \
  sed -i '/^  replicas: 2$/a\  selector:\n    matchLabels:\n      app: legacy-app' /opt/course/8/legacy-app.yaml
cat /opt/course/8/legacy-app.yaml
```

The sed appends a `selector.matchLabels` block right after the
`replicas: 2` line, at the same two-space indent as other `spec`
fields. `app: legacy-app` is chosen because that is the label the pod
template already carries; the selector must mirror the template, not
invent new labels. On the exam you would do the same edit in vim;
the only things that matter are correct indentation under `spec:`
and matching the template labels. Nothing else in the file changes.

## Step 5: apply cleanly and watch it come up

```bash
kubectl apply -f /opt/course/8/legacy-app.yaml
kubectl rollout status -n project-legacy deploy/legacy-app --timeout=120s
kubectl get deploy -n project-legacy
```

Expected: `deployment.apps/legacy-app created`, then
`deployment "legacy-app" successfully rolled out` and `2/2` in the
listing. Same name, namespace, replicas, labels, image and ports as
the 2018 original; only the apiVersion and the selector changed.

## Step 6: prove it

```bash
bash lab.sh verify
```

The verify re-applies the file (so the fix must be IN the file) and
checks the Deployment is 2/2 with the original intent preserved.

## What to remember for the exam

- Deployments, DaemonSets, ReplicaSets: `apps/v1` only, ever since
  1.16 removed `extensions/v1beta1` and the `apps/v1beta*` versions.
- `apps/v1` requires `spec.selector.matchLabels`, and it must match
  `spec.template.metadata.labels`; it is also immutable after
  creation.
- Fix old manifests by looping: apply, read the literal error, edit
  that one thing, apply again. Never rewrite the whole file.
- Edit the given file in place when the task says so; graders
  re-apply the file, not your cluster state.
- `kubectl explain <kind> --api-version=apps/v1` and a dry-run
  skeleton are the fastest schema references offline.
