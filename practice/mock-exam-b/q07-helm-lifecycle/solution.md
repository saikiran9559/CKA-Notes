# Q7 walkthrough: Helm release lifecycle

`solution.sh` runs the whole lifecycle end to end; this file explains
each step and the two traps hidden in it.

## The mental model first

A Helm release is a numbered stack of revisions: revision 1 is the
install, every upgrade adds one, and a ROLLBACK does not delete
anything, it adds a NEW revision that copies the old one. So after
install + upgrade + rollback you have 3 revisions, with revision 3
being a copy of revision 1. Trap number one: a plain `helm upgrade`
RESETS your custom values to chart defaults; you keep them with
`--reuse-values` or by re-passing every `--set`. Trap number two:
workload names come from the chart's fullname helper, not from a
rule you can assume; podinfo collapses `<release>-<chart>` to just
the release name because the release already contains "podinfo".

## Step 1: add the repo and refresh indexes

```bash
helm repo add podinfo https://stefanprodan.github.io/podinfo
helm repo update
```

Expected: `"podinfo" has been added to your repositories` and a
successful index refresh. Without the update, `--version 6.7.0`
can fail because the local index does not know the chart versions.

## Step 2: install revision 1 with a custom value

```bash
helm -n project-helm install web-podinfo podinfo/podinfo \
  --version 6.7.0 --set replicaCount=2 --wait
```

Expected: `STATUS: deployed`, `REVISION: 1`. `--version` pins the
chart (the task dictates 6.7.0), `--set replicaCount=2` is the
custom value the rest of the task revolves around, and `--wait`
blocks until the pods are ready so later checks do not race.

## Step 3: upgrade WITHOUT losing the value

```bash
helm -n project-helm upgrade web-podinfo podinfo/podinfo \
  --version 6.7.1 --reuse-values --wait
```

Expected: `REVISION: 2`, chart now podinfo-6.7.1. The whole point is
`--reuse-values`: omit it and Helm computes the upgrade from chart
DEFAULTS, so replicaCount silently drops back to 1 and the grader's
"2 ready replicas" check fails. Verify what the release remembers:

```bash
helm -n project-helm get values web-podinfo
```

Expected: `replicaCount: 2`.

## Step 4: roll back to revision 1

```bash
helm -n project-helm rollback web-podinfo 1 --wait
```

Expected: `Rollback was a success!`. The release is now on chart
6.7.0 again, but `helm history` will show REVISION 3 with the
description "Rollback to 1". Revision 2 still exists; rollbacks move
forward through history, never backward. That is why the grader
expects AT LEAST 3 revisions.

## Step 5: capture the history

```bash
helm -n project-helm history web-podinfo | tee /opt/course/7/history.txt
```

Expected: three lines after the header: revision 1 superseded
(install), revision 2 superseded (upgrade), revision 3 deployed
(Rollback to 1). `tee` writes the file AND shows it, so you see
immediately that the output landed.

## Step 6: sanity-check the cluster state

```bash
helm -n project-helm get values web-podinfo
kubectl -n project-helm get deploy
```

Expected: `replicaCount: 2` and a Deployment named `web-podinfo`
with 2/2 ready. Note the name: not `web-podinfo-podinfo`. The chart
fullname helper collapsed it. When a chart's naming surprises you,
read the truth from `helm -n project-helm get manifest web-podinfo`
instead of guessing.

## Step 7: run the grader

```bash
bash lab.sh verify
```

Expected: all green: release deployed on podinfo-6.7.0, >= 3
revisions, replicaCount=2 still set, 2 ready replicas, history file
present.

## What to remember for the exam

- Plain `helm upgrade` resets custom values to chart defaults; carry
  them with `--reuse-values` or re-pass every `--set`.
- A rollback CREATES a new revision copying the target one; history
  after install/upgrade/rollback is 3 revisions, latest "deployed".
- Pin chart versions with `--version`; check the release's effective
  values with `helm get values`, its objects with `helm get manifest`.
- Never assume `<release>-<chart>` naming; fullname helpers differ
  per chart, so resolve workload names via the rendered manifest.
- `helm history RELEASE` plus `-n NAMESPACE`: Helm is namespaced on
  every command, forgetting `-n` finds nothing and wastes minutes.
