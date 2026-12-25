# Scenario 03 walkthrough: Find the stray release and remove it

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Helm releases are NAMESPACED, and `helm list` without flags only
shows the current namespace. That is exactly how releases get
"lost": someone installs into an odd namespace, and a bare
`helm list` later shows nothing. The reflex is the same as kubectl's:
add `-A` to sweep the whole cluster. The other fact this drill
grades implicitly: `helm uninstall` removes the RELEASE's resources
but leaves the namespace standing, and it must not touch any other
release.

## Step 1: sweep the cluster for releases

```bash
helm list -A
```

Expected: a table whose NAMESPACE column answers task 1 directly:
`legacy` in `ops-archive`, `keep-me` in `prod-tools`. One flag, both
unknowns solved. If you had run plain `helm list` you would see
nothing and might wrongly conclude no releases exist.

## Step 2: record the namespace

```bash
echo "ops-archive" > /root/release-ns.txt
```

Expected: a single line, just the namespace name. The verifier
strips whitespace but nothing else; do not write "legacy
ops-archive" or the full table row.

## Step 3: uninstall the stray release, and only it

```bash
helm uninstall legacy -n ops-archive
```

Expected: `release "legacy" uninstalled`. The `-n` is mandatory:
uninstall is namespaced like everything else, and without it helm
looks in the current namespace, fails to find `legacy`, and errors
out. Note what this command does NOT do: it does not delete the
`ops-archive` namespace, and it has no effect on `keep-me`, which
lives in a different namespace and was never named.

## Step 4: confirm the end state

```bash
helm list -A
```

Expected: only `keep-me` remains, still `deployed`, same revision as
before. Re-running the sweep is the cheap proof that you removed
exactly one release and disturbed nothing else; the verifier also
compares keep-me's revision against the value it stored at setup.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: four greens: release-ns.txt names ops-archive, legacy gone
from the whole cluster, keep-me still deployed, keep-me's revision
untouched.

## What to remember for the exam

- `helm list` is namespaced; finding a release of unknown location
  is always `helm list -A` (same reflex as `kubectl get -A`).
- Every helm command that touches a release needs `-n <namespace>`,
  uninstall included.
- `helm uninstall` removes the release's resources, not the
  namespace they lived in.
- Answer files want exactly what was asked: one namespace name, one
  line, nothing extra.
- After any destructive helm action, re-list to prove the blast
  radius was exactly one release.
