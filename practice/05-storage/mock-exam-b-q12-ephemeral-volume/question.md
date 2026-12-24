# Q12: Generic ephemeral volume for a scratch workload

**Domain:** Storage | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Ephemeral Volumes](https://kubernetes.io/docs/concepts/storage/ephemeral-volumes/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup installs the local-path provisioner, it needs internet.)

## Task

Project Vault needs per-pod scratch storage that is PROVISIONED like
a PVC but LIVES AND DIES with the Pod: a generic ephemeral volume
(not emptyDir, because a StorageClass must control placement, and
not a standalone PVC, because nobody cleans those up).

Create a Pod `renderer` in Namespace `project-vault`:

1. Image `busybox:1.36`, command keeps it running and writes into
   `/scratch` (e.g. `sh -c "date > /scratch/started; sleep 1d"`)
2. One volume named `cache-vol`, defined as a generic EPHEMERAL
   volume whose claim template requests 200Mi from StorageClass
   `local-path`, accessMode ReadWriteOnce
3. Mounted at `/scratch`

Then write the name of the automatically created PVC into
`/opt/course/12/pvc-name.txt`.

## Acceptance criteria

- [ ] Pod running with an `ephemeral.volumeClaimTemplate` volume (not emptyDir, not a plain PVC ref)
- [ ] Auto-created PVC `renderer-cache-vol` Bound, 200Mi, class local-path, owned by the Pod
- [ ] `pvc-name.txt` holds the PVC name

## Hints

<details><summary>Hint 1: the syntax</summary>
Docs search "ephemeral volumes" -> "generic ephemeral volumes". The
volume entry is `ephemeral.volumeClaimTemplate.spec` and looks
exactly like a PVC spec inside the Pod. The controller names the
PVC `<pod>-<volume>`: renderer-cache-vol.
</details>

<details><summary>Hint 2: why this grading matters</summary>
The PVC has an ownerReference to the Pod: delete the Pod and the
PVC goes with it. That ownership (plus the name pattern) is what
distinguishes it from a manually created claim.
</details>
