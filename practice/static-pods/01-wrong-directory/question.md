# Scenario 01: The static pod that never appeared (silently)

**Domain:** static-pods | **Difficulty:** Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (pod confirmed absent). Start your timer!`

## Task

A teammate prepared a static pod manifest `web-static.yaml` for an
nginx pod named `web-static` and swears they deployed it on
controlplane, but `kubectl get po` shows nothing, and there are no
errors anywhere.

Make the static pod run. Constraint: do NOT modify the manifest's
CONTENT; the file itself is correct.

## Acceptance criteria

- [ ] pod `web-static-<node>` Running in default namespace
- [ ] the manifest content byte-identical to what the teammate wrote
      (setup recorded its checksum)
- [ ] no copy of the manifest left in the wrong location

## Hints

<details><summary>Hint 1: no pod AND no errors</summary>
Silence is itself the signature: a manifest OUTSIDE the directory
the kubelet watches is not broken, it is invisible. Find where the
kubelet looks: `grep staticPodPath /var/lib/kubelet/config.yaml`.
Then go looking for where the file actually is
(`find /etc /root -name 'web-static.yaml' 2>/dev/null`).
</details>

<details><summary>Hint 2: the fix</summary>
`mv` the file into the real staticPodPath. The kubelet picks it up
within seconds; no restart of anything needed.
</details>
