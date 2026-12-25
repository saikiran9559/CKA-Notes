# Scenario 04 walkthrough: Install with a values file, then prove which value won

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Helm merges values from three layers with fixed precedence, lowest
to highest: chart defaults < `-f` values file < `--set`. So one
install command can take the ticket's file AND the last-minute
override: `--set replicaCount=2` beats the file's 3, while the
file's OTHER key (ui.message) still applies because precedence is
per-key, not per-source. Afterwards `helm get values` has two faces:
plain output shows only what YOU supplied (file and --set merged),
and `--all` shows the computed whole with chart defaults merged in.
That pair answers "what did we change" vs "what is actually
running".

## Step 1: write the ticket's values file

```bash
cat > /root/web-values.yaml <<'EOF'
replicaCount: 3
ui:
  message: "cka practice"
EOF
```

Expected: a two-key file. `ui.message` is NESTED: `ui:` on one line,
`message:` indented under it. Writing `ui.message: "cka practice"`
as a literal flat key would create a key named "ui.message" and the
chart would never see it; dotted paths only mean nesting on the
`--set` command line, not inside YAML.

## Step 2: one install, both value sources

```bash
helm install shop podinfo/podinfo --version 6.5.4 \
  -n valuesns --create-namespace \
  -f /root/web-values.yaml \
  --set replicaCount=2
```

Expected: `STATUS: deployed`. What each piece delivers:
- `-f /root/web-values.yaml`: the ticket's file, bringing
  replicaCount 3 and the ui message.
- `--set replicaCount=2`: the change request; --set outranks the
  file, so 2 wins the conflict. The file's ui.message has no
  competitor and applies untouched.
- `--version 6.5.4`, `-n valuesns --create-namespace`: dictated
  pinning and helm-side namespace creation, as in every install.

The task forbids fixing anything afterwards: precedence must produce
the end state in this single command.

## Step 3: record the two views of the values

```bash
helm get values shop -n valuesns -o yaml > /root/user-values.yaml
helm get values shop -n valuesns -o yaml --all > /root/all-values.yaml
```

Expected: user-values.yaml contains ONLY `replicaCount: 2` and the
ui block: your merged inputs, with --set's winner recorded, and no
chart defaults (no `repository:` key). all-values.yaml is much
bigger: the same values merged over every chart default, including
`repository: ghcr.io/stefanprodan/podinfo`. Mixing these two up (or
using `--all` for both) is the trap the verifier checks from both
directions.

## Step 4: sanity-check what actually runs

```bash
kubectl rollout status deploy shop-podinfo -n valuesns --timeout=120s
kubectl get deploy shop-podinfo -n valuesns -o jsonpath='{.spec.replicas}{"\n"}'
```

Expected: `2`. The deployment (chart fullname `shop-podinfo`) runs 2
replicas, proving --set beat the file, and its pod spec carries the
`PODINFO_UI_MESSAGE` env var set to "cka practice", proving the file
really was passed and not skipped.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: all green: the values file dictates 3 and the message, the
release is deployed at podinfo-6.5.4, the deployment runs 2
replicas, the message is live, user-values.yaml holds only supplied
values, all-values.yaml includes chart defaults.

## What to remember for the exam

- Precedence, low to high: chart defaults < `-f` file < `--set`; a
  later `-f` also beats an earlier one. Per-key, so non-conflicting
  file keys still apply.
- `helm get values` = what you supplied; `helm get values --all` =
  the computed whole. Know which one a question is asking for.
- Nested values in a FILE need real YAML nesting; the dotted
  shorthand belongs to `--set` only.
- One command can carry both `-f` and `--set`; you never need a
  second operation to apply an override.
- Chart fullname convention `<release>-<chart>` finds the workload:
  here, deploy `shop-podinfo`.
