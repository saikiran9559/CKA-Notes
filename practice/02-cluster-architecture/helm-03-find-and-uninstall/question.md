# Scenario 03: Find the stray release and remove it

**Domain:** helm | **Difficulty:** Easy | **Time:** ~6 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Someone installed a Helm release named `legacy` in SOME namespace
of this cluster; nobody remembers which. A second release named
`keep-me` also exists and is in active use.

1. Find which namespace `legacy` lives in and write JUST the
   namespace name to `/root/release-ns.txt` (single line).
2. Uninstall `legacy`.
3. Do not disturb `keep-me` in any way.

## Acceptance criteria

- [ ] `/root/release-ns.txt` contains exactly the right namespace
- [ ] release `legacy` is gone from the whole cluster
- [ ] release `keep-me` still deployed, same revision as before

## Hints

<details><summary>Hint 1: releases are namespaced</summary>
`helm list` only shows the current namespace, which is how releases
get "lost". `helm list -A` shows every release with its NAMESPACE
column.
</details>

<details><summary>Hint 2: uninstalling</summary>
`helm uninstall legacy -n <the-namespace>`. Note it removes the
release's resources but NOT the namespace itself.
</details>
