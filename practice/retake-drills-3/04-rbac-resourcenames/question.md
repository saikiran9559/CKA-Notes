# Drill 3-4: Read ONE secret, not the keys to the kingdom

**Domain:** Cluster Architecture | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [RBAC: referring to resources](https://kubernetes.io/docs/reference/access-authn-authz/rbac/#referring-to-resources) | [Checking API access](https://kubernetes.io/docs/reference/access-authn-authz/authorization/#checking-api-access)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `vault` holds several Secrets. The reporting job must read
exactly ONE of them (`report-token`) and nothing else, not even the
names of the others.

1. ServiceAccount `reporter` in `vault` (setup created it).
2. Create Role `token-reader` in `vault` that allows `get` on
   secrets, restricted via `resourceNames` to `report-token` only.
3. RoleBinding `token-reader-binding`: the Role to SA `reporter`.
4. Prove the boundary with impersonation
   (`--as=system:serviceaccount:vault:reporter`) and save the two
   outcomes:
   - `get secret report-token` (yes) -> `/root/r3-4-allowed.txt`
   - `get secret db-root-pass` (no) -> `/root/r3-4-denied.txt`
5. Do NOT grant `list` or `watch`. Know WHY list is pointless here:
   `resourceNames` cannot restrict list (list has no name), so
   granting it would expose every secret name. The exam phrases this
   as "least privilege".

## Acceptance criteria

- [ ] Role token-reader: get on secrets, resourceNames [report-token], nothing wider
- [ ] RoleBinding to the reporter SA
- [ ] can-i matrix: get report-token yes; get db-root-pass no; list secrets no
- [ ] both evidence files written

## Hints

<details><summary>Hint 1: imperative shortcut</summary>
`kubectl create role token-reader -n vault --verb=get
--resource=secrets --resource-name=report-token` then
`kubectl create rolebinding token-reader-binding -n vault
--role=token-reader --serviceaccount=vault:reporter`. The
`--resource-name` flag is the part nobody remembers; it exists.
</details>

<details><summary>Hint 2: testing as a ServiceAccount</summary>
`kubectl auth can-i get secret/report-token -n vault
--as=system:serviceaccount:vault:reporter`. The `secret/NAME` form
makes can-i evaluate resourceNames; asking about `secrets` in
general answers for ALL names and will say no, which is correct and
confuses people.
</details>
