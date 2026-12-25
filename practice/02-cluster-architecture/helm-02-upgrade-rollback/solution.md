# Scenario 02 walkthrough: Upgrade a release, then roll it back

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Helm's history is append-only, and that model IS this scenario's
lesson. Revision 1 is the install (6.5.4), revision 2 is your
upgrade (6.6.0), and a rollback does NOT rewind to 1: it APPENDS
revision 3 whose content equals revision 1. So "rolled back" ends at
revision 3, not 1. The second lesson rides along: a plain
`helm upgrade` RESETS values to chart defaults, so the custom
`replicaCount: 2` would silently drop to 1 unless you pass
`--reuse-values` (or repeat every `--set`).

## Step 1: upgrade to 6.6.0, keeping the values

```bash
helm upgrade web podinfo/podinfo \
  --version 6.6.0 \
  -n upgradens \
  --reuse-values \
  --wait --timeout 3m
```

Expected: the upgrade completes and the release is `deployed`. Why
each flag:
- `--version 6.6.0`: the explicit target; omitting it would jump to
  whatever is newest in the repo.
- `--reuse-values`: carries the install-time `replicaCount: 2`
  forward. Without it the chart default (1 replica) wins and the
  "values must survive" criterion fails.

Do not skip this step even though the version "misbehaves": the
grader checks history to confirm the 6.6.0 upgrade HAPPENED.

## Step 2: read the history before rolling back

```bash
helm history web -n upgradens
```

Expected:

```
REVISION  STATUS      CHART           DESCRIPTION
1         superseded  podinfo-6.5.4   Install complete
2         deployed    podinfo-6.6.0   Upgrade complete
```

Revision 1 is the known-good state; that number is what the
rollback command needs.

## Step 3: roll back to revision 1

```bash
helm rollback web 1 -n upgradens --wait --timeout 3m
```

Expected: `Rollback was a success!`. Internally helm re-applies
revision 1's chart and values as a brand-new revision; nothing is
deleted from history.

## Step 4: verify the revision arithmetic and the values

```bash
helm history web -n upgradens
helm get values web -n upgradens
```

Expected history:

```
1  superseded  podinfo-6.5.4  Install complete
2  superseded  podinfo-6.6.0  Upgrade complete
3  deployed    podinfo-6.5.4  Rollback to 1
```

Current revision 3, chart back at 6.5.4, description "Rollback to
1". The values output still shows `replicaCount: 2`: it survived
the whole round trip because step 1 used `--reuse-values` and the
rollback restored revision 1's values anyway.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: five greens: 6.6.0 appears in history, current chart
podinfo-6.5.4, status deployed, revision exactly 3, replicaCount 2
intact.

## What to remember for the exam

- Rollback APPENDS a revision; after install + upgrade + rollback
  the current revision is 3, not 1. Expect graders to check the
  number.
- Plain `helm upgrade` resets values to chart defaults. Carry
  overrides with `--reuse-values` or by repeating every `--set`.
- The loop is always: `helm history` to pick the revision, then
  `helm rollback <release> <rev> -n <ns>`.
- Pin `--version` on every upgrade; an unpinned upgrade drifts to
  the repo's newest chart.
- `helm get values` is the fast proof of what survived an operation.
