# Scenario 05: Rebind a Released PV (Retain aftermath)

**Domain:** Storage / Troubleshooting | **Difficulty:** Hard | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (new-claim confirmed Pending, PV Released). Start your timer!`

## Task

A PV `keep-pv` (reclaim policy `Retain`) was used by a claim that
has since been deleted. The team created a replacement claim
`new-claim` in namespace `rebind` with a perfectly matching spec,
but it sits Pending forever.

Fix it so that:
- `new-claim` binds `keep-pv`
- the PV object is NOT deleted and recreated (it guards real data;
  its reclaim policy and capacity must stay untouched)

## Acceptance criteria

- [ ] `keep-pv` is Bound, its claimRef points at `new-claim`
- [ ] `new-claim` is Bound to `keep-pv`
- [ ] the ORIGINAL PV object survived (the verifier compares its UID
      against the one recorded at setup)
- [ ] reclaim policy still `Retain`, capacity still 1Gi

## Hints

<details><summary>Hint 1: why Pending despite a perfect match?</summary>
`k get pv keep-pv` shows STATUS Released, and
`k get pv keep-pv -o yaml` shows a leftover `spec.claimRef` still
pointing at the DELETED claim (name + uid). A Released PV is
reserved for that exact dead claim; no other claim may bind it.
</details>

<details><summary>Hint 2: the fix</summary>
Remove the stale claimRef; the PV flips to Available and binds:

```bash
kubectl patch pv keep-pv --type=json -p '[{"op":"remove","path":"/spec/claimRef"}]'
```

(or `k edit pv keep-pv` and delete the whole claimRef block).
</details>
