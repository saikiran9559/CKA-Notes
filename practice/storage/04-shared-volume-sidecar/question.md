# Scenario 04: emptyDir shared between containers

**Domain:** Storage / Workloads | **Difficulty:** Easy-Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Create a pod `content-pod` in namespace `sharens` with:

1. A volume named `shared`, type `emptyDir` (no size, no medium).
2. Container `writer`, image `busybox:1.36`, appending a line like
   `<date> generated` to `/data/out.log` every 2 seconds.
3. Container `reader`, image `busybox:1.36`, running
   `tail -F /data/out.log`.
4. BOTH containers mount `shared` at `/data`.

Then prove the share: `k logs content-pod -n sharens -c reader`
must show the writer's lines.

## Acceptance criteria

- [ ] pod Running, READY 2/2
- [ ] volume `shared` is emptyDir, mounted at /data in both containers
- [ ] reader's logs contain lines written by writer

## Hints

<details><summary>Hint 1: the command shapes</summary>
Both are the stock patterns:
writer: `["sh", "-c", "while true; do echo $(date) generated >> /data/out.log; sleep 2; done"]`
reader: `["sh", "-c", "tail -F /data/out.log"]`
Shell form = EXACTLY three array items; script is ONE string.
</details>

<details><summary>Hint 2: generate, then add the second container</summary>
`k run content-pod --image=busybox:1.36 -n sharens $do --command -- sh -c '<writer script>' > pod.yaml`
then duplicate the container block for reader and add volumes/mounts.
</details>
