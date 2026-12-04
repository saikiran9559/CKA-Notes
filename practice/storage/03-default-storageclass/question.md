# Scenario 03: New StorageClass, switch the default

**Domain:** Storage | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

1. Create a StorageClass named `slow-storage`:
   - provisioner `rancher.io/local-path`
   - `volumeBindingMode: WaitForFirstConsumer`
   - `reclaimPolicy: Delete`
2. Make `slow-storage` the cluster's DEFAULT StorageClass, and make
   sure the previous default (`local-path`) is no longer a default
   (exactly one default must remain).
3. Create a PVC `quiet-claim` in namespace `scdemo`, request
   `100Mi`, WITHOUT naming any storageClassName (the point: it must
   pick up the new default).
4. Create a pod `quiet-pod` (image `nginx:1.27`) in `scdemo`
   mounting `quiet-claim` at `/data`.

## Acceptance criteria

- [ ] `slow-storage` exists with the exact fields above
- [ ] `k get sc` shows `(default)` ONLY next to slow-storage
- [ ] `quiet-claim` ended up with class `slow-storage` and is Bound
- [ ] `quiet-pod` Running with the claim at /data

## Hints

<details><summary>Hint 1: no imperative command for SC</summary>
Docs search "storage classes" for the YAML skeleton; it is 6 lines.
</details>

<details><summary>Hint 2: flipping the default</summary>
The default is just an annotation:
`storageclass.kubernetes.io/is-default-class: "true"`. Patch it to
"false" on local-path and "true" on slow-storage (docs search:
"change default storage class" has both patch commands copyable).
</details>

<details><summary>Hint 3: claim stuck Pending</summary>
WaitForFirstConsumer = it binds only when a pod uses it. Pending
BEFORE the pod exists is correct behavior; finish task 4 first.
If it stays Pending after the pod runs, the claim probably got the
OLD default class (created before you flipped?): delete and
recreate it.
</details>
