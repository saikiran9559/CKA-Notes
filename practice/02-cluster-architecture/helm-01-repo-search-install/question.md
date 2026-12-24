# Scenario 01: Add a repo and install a specific chart version

**Domain:** helm | **Difficulty:** Easy-Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

1. Add the chart repository `https://stefanprodan.github.io/podinfo`
   under the local name `podinfo`, and refresh the local index.
2. List the available versions of the `podinfo/podinfo` chart and
   confirm `6.5.4` exists (know WHICH command does this; it will be
   asked).
3. Install chart `podinfo/podinfo` version `6.5.4`:
   - release name `web`
   - namespace `helmdrill` (create it via the helm flag, not kubectl)
   - override the value `replicaCount` to `2`

## Acceptance criteria

- [ ] `helm repo list` shows `podinfo` pointing at the URL above
- [ ] release `web` in `helmdrill` is `deployed`, chart `podinfo-6.5.4`
- [ ] the release runs 2 replicas, and `helm get values web` shows
      the override (set via helm, not kubectl scale)

## Hints

<details><summary>Hint 1: the opening moves</summary>
`helm repo add <name> <url>` then `helm repo update`. Search what
you registered: `helm search repo podinfo --versions | head`.
</details>

<details><summary>Hint 2: the install flags</summary>
`helm install <release> <repo>/<chart> --version X -n <ns>
--create-namespace --set key=value`. Release name is YOUR choice of
positional arg one; the chart is arg two.
</details>
