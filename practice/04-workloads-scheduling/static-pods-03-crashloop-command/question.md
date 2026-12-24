# Scenario 03: Static pod visible but crash-looping

**Domain:** static-pods | **Difficulty:** Medium | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (CrashLoopBackOff confirmed). Start your timer!`

## Task

The static pod `worker-static` shows up in kubectl, but it never
stays up: CrashLoopBackOff, restart count climbing.

Diagnose WHY it exits and fix the manifest so the pod runs a
busybox container that stays alive (keep image busybox:1.36; the
pod's purpose is to idle).

## Acceptance criteria

- [ ] pod `worker-static-<node>` Running and NOT restarting anymore
- [ ] image still busybox:1.36
- [ ] you can explain the previous exit code (check before fixing!)

## Hints

<details><summary>Hint 1: the pod exists, so normal tools work</summary>
`k describe po worker-static-<node>`: read Last State, Exit Code,
and the Command. `k logs worker-static-<node> -p` shows the
PREVIOUS attempt's output; empty logs + exit code 1/2 with a shell
command = the command itself, not the app.
</details>

<details><summary>Hint 2: editing static pods</summary>
`k edit` does NOT work on mirror pods (rejected or reverted); the
fix surface is the FILE:
`vi /etc/kubernetes/manifests/worker-static.yaml`, correct the
command (a keep-alive shape like sleep), save, kubelet restarts it.
</details>
