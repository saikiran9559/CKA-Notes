# Scenario 02: Upgrade a release, then roll it back

**Domain:** helm | **Difficulty:** Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (release web at 6.5.4, revision 1). Start your timer!`

## Task

A release `web` (chart `podinfo/podinfo` version `6.5.4`) runs in
namespace `upgradens` with a custom `replicaCount` of 2.

1. Upgrade the release to chart version `6.6.0`, KEEPING the
   existing custom values (the replica count must survive).
2. The new version misbehaves (pretend). Roll the release back to
   its original revision.
3. Know what `helm history web -n upgradens` shows afterwards; the
   revision arithmetic is the lesson.

## Acceptance criteria

- [ ] history shows the 6.6.0 upgrade HAPPENED (no skipping step 1)
- [ ] current state: chart back at `podinfo-6.5.4`, status `deployed`
- [ ] current revision is 3 (rollback CREATES a revision, it does
      not rewind to one)
- [ ] `replicaCount: 2` still in the release values

## Hints

<details><summary>Hint 1: keeping values on upgrade</summary>
A plain `helm upgrade` RESETS values to chart defaults. Either pass
`--reuse-values` or repeat your `--set`. Check what survived with
`helm get values web -n upgradens`.
</details>

<details><summary>Hint 2: rolling back</summary>
`helm history <release> -n <ns>` to see revisions, then
`helm rollback <release> <revision> -n <ns>`. Revision 1 is the
install, 2 is your upgrade; after rollback, history has a THIRD
entry whose description says "Rollback to 1".
</details>
