# Scenario 05 walkthrough: helm says deployed, the app says otherwise

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Helm's `deployed` status means "the last helm operation succeeded",
nothing more. Helm never watches pod health, so a release can be
deployed AND down at the same time; both monitoring and the on-call
engineer were right. When that happens, diagnose at the pod level,
then trace the bad input back to the release's VALUES with
`helm get values`. And check `helm history` before reaching for
rollback: a release installed broken has only revision 1, so there
is no good revision to return to. The only honest fix is an upgrade
with the corrected value, carrying the old values forward.

## Step 1: list all releases and capture the file

```bash
helm list -A > /root/releases.txt
```

Expected: `payments` in namespace `pay-prod`, status `deployed`.
That status is the misleading part of this whole scenario; the file
is also graded output, so write it before touching anything.

## Step 2: go to the pods for the truth

```bash
kubectl get pods -n pay-prod
```

Expected: both payments pods in `ImagePullBackOff`. `kubectl
describe pod <name> -n pay-prod` shows the failing pull:
`ghcr.io/stefanprodan/podinfo:6.5.99`, a tag that does not exist.
The app is down because the image never arrived; helm's status never
noticed.

## Step 3: trace the bad tag to its source

```bash
helm get values payments -n pay-prod
helm history payments -n pay-prod
```

Expected values: `image.tag: 6.5.99` alongside `replicaCount: 2`:
the broken tag came in as an install-time VALUE, so the fix belongs
in helm, not kubectl. Expected history: ONLY revision 1. This kills
the rollback idea: the release was BORN broken, there is no earlier
good revision. The fix must be a new, corrected revision.

## Step 4: upgrade with the corrected value

```bash
helm upgrade payments podinfo/podinfo -n pay-prod \
  --version 6.5.4 \
  --reuse-values \
  --set image.tag=6.5.4
```

Both extra flags defuse a trap:
- `--reuse-values`: a plain upgrade resets values to chart defaults,
  silently dropping `replicaCount` back to 1 and failing the
  "replicaCount: 2 must survive" criterion.
- `--version 6.5.4`: omitting it jumps the chart to the repo's
  newest version, failing "the chart must stay at 6.5.4".

`--set image.tag=6.5.4` then overrides just the one broken key on
top of the reused values. No uninstall, no kubectl edit: the grader
reads helm's own record, and a kubectl patch would never appear
there.

## Step 5: watch the recovery and the new revision

```bash
kubectl rollout status deploy payments-podinfo -n pay-prod --timeout=120s
helm history payments -n pay-prod
```

Expected: the rollout completes with 2 ready pods running
`ghcr.io/stefanprodan/podinfo:6.5.4`, and history now shows revision
2 (`Upgrade complete`): the fix landed as an append, with revision 1
preserved as the record of the broken install.

## Step 6: prove it

```bash
bash lab.sh verify
```

Expected: all green: releases.txt captured, helm values carry tag
6.5.4 and replicaCount 2, release deployed, chart still
podinfo-6.5.4, revision >= 2, deployment on the right image with 2
pods Ready.

## What to remember for the exam

- `deployed` only means the last helm operation succeeded; always
  confirm health at the pod level.
- Trace bad config to its source: `kubectl describe pod` names the
  symptom, `helm get values` names the cause.
- `helm history` BEFORE rollback: only one revision means nothing to
  roll back to; fix forward with an upgrade.
- Fix-forward upgrades need both `--reuse-values` (keep overrides)
  and `--version` (keep the chart pinned); each omission fails a
  different requirement.
- Never patch helm-managed workloads with kubectl: helm's recorded
  values stay wrong and the next upgrade reverts your patch.
