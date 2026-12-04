# Scenario 05: Log hunt (container output streams)

**Domain:** Troubleshooting / Logs | **Difficulty:** Easy-Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `loghunt` contains a logging pod and three web pods, one
of which is broken.

1. Save ALL log lines containing `ERROR` from the pod `app-logger`
   to `/root/errors.txt` (only ERROR lines, nothing else; the pod
   has finished writing, no need to wait).
2. Exactly one of the pods `web-1`, `web-2`, `web-3` is
   crash-looping. Write JUST ITS NAME to `/root/broken.txt`
   (single line, e.g. `web-9`).
3. Find the reason its container keeps dying from its PREVIOUS
   attempt's logs and the describe output; you will need the
   `-p` flag. Nothing to submit for this step, but do it; it is
   the actual skill.

## Acceptance criteria

- [ ] `/root/errors.txt` contains every ERROR line and no other lines
- [ ] `/root/broken.txt` contains exactly the broken pod's name

## Hints

<details><summary>Hint 1: task 1</summary>
`k logs app-logger -n loghunt | grep ERROR > /root/errors.txt`
</details>

<details><summary>Hint 2: task 2</summary>
`k get po -n loghunt` and read the RESTARTS column; the
crash-looper is the one with a climbing count /
CrashLoopBackOff status.
</details>

<details><summary>Hint 3: task 3</summary>
`k logs <pod> -n loghunt -p` shows the PREVIOUS (crashed)
container's output; without -p you see the current attempt, often
empty. `k describe po <pod> -n loghunt` shows Last State and exit
code alongside.
</details>
