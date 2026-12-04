# Scenario 06: local PV with nodeAffinity (data lives on ONE node)

**Domain:** Storage | **Difficulty:** Hard | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Setup prints the TARGET NODE (the worker on a 2-node playground,
controlplane on a 1-node one). Wait for:
`Environment ready. Target node: <name>. Start your timer!`

## Task

The target node has fast disks at `/mnt/local-disk`. Expose them
properly, with a `local` PV (NOT hostPath), so the scheduler knows
where the data lives:

1. StorageClass `local-disks`:
   - provisioner `kubernetes.io/no-provisioner`
   - `volumeBindingMode: WaitForFirstConsumer`
2. PV `local-pv`: capacity `1Gi`, `ReadWriteOnce`, class
   `local-disks`, type `local` with path `/mnt/local-disk`, and the
   REQUIRED `nodeAffinity` pinning it to the target node.
3. PVC `local-claim` in namespace `localns`, request `500Mi`,
   class `local-disks`.
4. Pod `local-pod` in `localns`, image `busybox:1.36`, command
   `sleep 3600`, mounting the claim at `/disk`.
5. Prove the chain:
   `k exec local-pod -n localns -- sh -c 'echo pinned > /disk/proof.txt'`

## Acceptance criteria

- [ ] SC, PV, PVC, pod all as specified; PVC Bound to `local-pv`
- [ ] the pod was scheduled on the TARGET node without any
      nodeSelector on the pod (the PV's nodeAffinity + WFC steer it)
- [ ] `/mnt/local-disk/proof.txt` exists on the target node

## Hints

<details><summary>Hint 1: where the YAML lives</summary>
Docs search "local volumes" (concepts page "Volumes", section
local): it has a complete local PV example WITH the nodeAffinity
block. Copy it; hand-typing nodeAffinity under pressure is a trap.
</details>

<details><summary>Hint 2: the nodeAffinity shape</summary>

```yaml
  nodeAffinity:
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values: ["<target-node>"]
```

On a local PV this block is MANDATORY; the API rejects the PV
without it (unlike hostPath, which is silently per-node).
</details>

<details><summary>Hint 3: PVC Pending after creating it</summary>
WaitForFirstConsumer again: with no-provisioner classes the claim
binds only when the pod schedules. Create the pod, then watch both
go Bound/Running together.
</details>
