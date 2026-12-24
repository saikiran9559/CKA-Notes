# Q3: No shell, no exec: debug with an ephemeral container

**Domain:** Troubleshooting | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Ephemeral Containers](https://kubernetes.io/docs/concepts/workloads/pods/ephemeral-containers/) | [Debugging with an ephemeral debug container](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/#ephemeral-container)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (exec confirmed impossible). Start your timer!`

## Task

The Pod `secure-app` in Namespace `project-shield` runs a shell-less
image: `kubectl exec` fails because there is no shell and no
binaries inside. Security insists the Pod must NOT be deleted or
recreated.

1. Attach an ephemeral debug container named `debugger` (image
   `busybox:1.36`) to `secure-app`, TARGETING the container `app`
   so you share its process namespace
2. From inside, inspect PID 1 of the target container and write the
   value of `/proc/1/comm` (the binary name) into
   `/opt/course/3/pid1.txt` on the controlplane
3. The Pod must still be the original one afterwards (same UID),
   with the ephemeral container visible in its status

## Acceptance criteria

- [ ] Pod `secure-app` untouched (original UID, still Running)
- [ ] Ephemeral container `debugger` with targetContainerName `app` present
- [ ] `pid1.txt` holds the right binary name

## Hints

<details><summary>Hint 1: the command</summary>
`k -n project-shield debug -it secure-app --image=busybox:1.36
--container=debugger --target=app -- sh`. The `--target` is what
puts you into the app container's process namespace; without it
/proc/1 is the debug container's own shell.
</details>

<details><summary>Hint 2: getting the answer out</summary>
Inside: `cat /proc/1/comm`. Type it over into the file on the
controlplane, or run the debug non-interactively:
`k -n project-shield debug secure-app --image=busybox:1.36 --container=debugger --target=app -- cat /proc/1/comm`
and capture the output (attach may need a second for logs:
`k logs secure-app -c debugger`).
</details>
