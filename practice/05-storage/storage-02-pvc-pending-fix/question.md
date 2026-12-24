# Scenario 02: Fix the Pending PVC (binding rules)

**Domain:** Storage / Troubleshooting | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (PVC confirmed Pending). Start your timer!`

## Task

A teammate deployed a PV `pv-logs`, a PVC `logs-claim`, and a pod
`log-writer` in namespace `fixit`. The pod is stuck Pending and so
is the claim.

Fix things so that:
- `logs-claim` binds the EXISTING `pv-logs`
- pod `log-writer` reaches Running and keeps writing to `/logs`

Constraints:
- Do NOT modify or recreate the PV.
- Do NOT create any StorageClass.
- The pod spec is correct; leave it alone (it will start by itself
  once its claim binds).

## Acceptance criteria

- [ ] `logs-claim` is Bound, `.spec.volumeName` is `pv-logs`
- [ ] pod `log-writer` is Running
- [ ] `pv-logs` untouched (still 2Gi, class `manual`)

## Hints

<details><summary>Hint 1: why is it Pending?</summary>
`k describe pvc logs-claim -n fixit` events, then compare the PVC
and PV side by side: `k get pv pv-logs -o yaml` vs
`k get pvc logs-claim -n fixit -o yaml`. Check ALL binding rules:
storageClassName equal? request <= capacity? access modes subset?
</details>

<details><summary>Hint 2: my edit is rejected</summary>
PVC spec is immutable except for size increases on expandable
classes. The fix path is: save the YAML, delete the claim, fix the
two wrong fields, apply again. The pod can stay; it starts once the
claim binds.
</details>
