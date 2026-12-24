# Scenario 04: Install with a values file, then prove which value won

**Domain:** helm | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup registers the `podinfo` repo for you; this scenario is about
values, not repos.)

## Task

A deploy ticket arrives with a values file AND a last-minute change
request, so two sources disagree about the replica count. Deliver
exactly what the ticket asks:

1. Create `/root/web-values.yaml` containing:
   - `replicaCount: 3`
   - `ui.message: "cka practice"` (nested under `ui:`)
2. Install chart `podinfo/podinfo` version `6.5.4`:
   - release name `shop`, namespace `valuesns` (create it via the
     helm flag)
   - pass the values file from step 1
   - AND, in the SAME install command, override `replicaCount` to
     `2` with `--set` (the change request; it must beat the file)
3. Record what helm thinks the release's values are:
   - the USER-SUPPLIED values only, into `/root/user-values.yaml`
   - the fully COMPUTED values (chart defaults merged with yours),
     into `/root/all-values.yaml`

Do not scale with kubectl and do not edit the release afterwards;
one install command must produce the end state.

## Acceptance criteria

- [ ] `/root/web-values.yaml` dictates 3 replicas and the ui message
- [ ] release `shop` deployed in `valuesns`, chart `podinfo-6.5.4`
- [ ] the deployment runs 2 replicas (`--set` beat the file)
- [ ] the ui message from the file is live in the pod spec (the file
      was really passed, not skipped)
- [ ] `/root/user-values.yaml` holds ONLY what you supplied
      (replicaCount 2, the ui message; no chart defaults)
- [ ] `/root/all-values.yaml` holds the merged result including
      chart defaults (e.g. the image repository)

## Hints

<details><summary>Hint 1: combining -f and --set</summary>
Both can be given on one install:
`helm install shop podinfo/podinfo -f /root/web-values.yaml --set replicaCount=2 ...`.
Precedence is fixed: `--set` beats `-f`, and a later `-f` beats an
earlier one. The file's other keys (ui.message) still apply.
</details>

<details><summary>Hint 2: the two faces of get values</summary>
`helm get values shop -n valuesns -o yaml` prints only what YOU
supplied (file merged with --set). Add `--all` to see the computed
whole, chart defaults included. That pair answers "what did we
change" vs "what is actually running".
</details>
