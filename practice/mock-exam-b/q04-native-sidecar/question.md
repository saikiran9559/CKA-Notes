# Q4: Add a native sidecar to an existing Deployment

**Domain:** Workloads & Scheduling | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Sidecar Containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The Deployment `cleaner` in Namespace `project-mercury` writes its
log to `/var/log/cleaner/cleaner.log` inside an emptyDir volume
named `logs`, so `kubectl logs` shows nothing.

Add a NATIVE SIDECAR container (an init container that keeps
running) named `logger` to the Deployment:

1. Image `busybox:1.36`, command
   `sh -c "tail -n+1 -f /var/log/cleaner/cleaner.log"`
2. It must be defined in `initContainers` with the restartPolicy
   that makes it a sidecar, NOT as a second regular container
3. It mounts the existing `logs` volume at `/var/log/cleaner`
4. After the rollout, `kubectl logs <pod> -c logger` must stream the
   application log

## Acceptance criteria

- [ ] `logger` is an initContainer with `restartPolicy: Always`
- [ ] The Deployment still has exactly ONE regular container
- [ ] Rollout complete, pod Running with the sidecar started
- [ ] `kubectl logs -c logger` shows the cleaner log lines

## Hints

<details><summary>Hint 1: what makes it "native"</summary>
Docs search "sidecar containers": a sidecar is an entry in
`spec.template.spec.initContainers` with container-level
`restartPolicy: Always` (the ONLY restartPolicy value allowed on an
init container). It starts before the main container and keeps
running for the Pod's whole life. GA since v1.33.
</details>

<details><summary>Hint 2: editing the deployment</summary>
`k -n project-mercury edit deploy cleaner` and add the
initContainers block next to `containers:` in the pod template,
reusing the existing `logs` volume in its volumeMounts.
</details>
