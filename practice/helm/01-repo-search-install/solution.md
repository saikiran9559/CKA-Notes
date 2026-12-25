# Scenario 01 walkthrough: Add a repo and install a specific chart version

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Every exam Helm question starts with the same opening sequence: add
the repo, update the index, search for the version, install. `helm
repo update` is the apt-update of Helm: without it you install from
a stale (or empty) local index. Version listing lives in
`helm search repo <name> --versions`; `search hub` queries all of
ArtifactHub, `search repo` queries only what YOU added, and the
exam wants the latter. Finally, configuration changes must go
THROUGH helm (`--set`), because helm records your values with the
release; a kubectl change is invisible to helm and gets reverted by
the next upgrade.

## Step 1: register the repo and refresh the index

```bash
helm repo add podinfo https://stefanprodan.github.io/podinfo
helm repo update
```

Expected: `"podinfo" has been added to your repositories`, then a
successful index refresh. The local name `podinfo` is what you will
type as the `<repo>/` prefix from now on.

## Step 2: list the versions and confirm 6.5.4 exists

```bash
helm search repo podinfo --versions | head -5
```

Expected: a table of chart versions, `6.5.4` among them. This is the
command the task says "will be asked": `--versions` turns the
one-line-per-chart summary into one line PER VERSION. Without the
flag you only see the latest and cannot confirm an older version
exists.

## Step 3: install the dictated release

```bash
helm install web podinfo/podinfo \
  --version 6.5.4 \
  -n helmdrill --create-namespace \
  --set replicaCount=2 \
  --wait --timeout 2m
```

Flag by flag:
- `web` then `podinfo/podinfo`: positional arg one is YOUR release
  name, arg two is repo/chart. Swapping them is a classic slip.
- `--version 6.5.4`: the CHART version from step 2's listing; omit
  it and you silently get the newest.
- `-n helmdrill --create-namespace`: the task demands the namespace
  be created by the helm flag, not kubectl.
- `--set replicaCount=2`: lands the override in the release's
  recorded values. `kubectl scale` would change the Deployment but
  NOT helm's record, and the next upgrade would silently revert it;
  that is exactly why the grader reads `helm get values`.

Expected: `STATUS: deployed` after the wait completes.

## Step 4: read back what helm recorded

```bash
helm list -n helmdrill
helm get values web -n helmdrill
```

Expected: the release shows `deployed` with chart `podinfo-6.5.4`,
and the values output is exactly `replicaCount: 2`. The deployment
the chart created is named `web-podinfo` (the chart's fullname
convention: `<release>-<chart>`), running 2 replicas.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: five greens: repo URL registered, release deployed, chart
podinfo-6.5.4, override recorded in helm values, deployment at 2
replicas.

## What to remember for the exam

- Opening sequence, always: `helm repo add`, `helm repo update`,
  `helm search repo <x> --versions`, `helm install`.
- `search repo` = your repos; `search hub` = all of ArtifactHub.
  Version listings need `--versions`.
- Install anatomy: `helm install <release> <repo>/<chart> --version
  X -n <ns> --create-namespace --set k=v`.
- Change values through helm, never kubectl: helm's recorded values
  are what graders (and future upgrades) read.
- Chart resources are usually named `<release>-<chart>`; find them
  by name, do not guess labels.
