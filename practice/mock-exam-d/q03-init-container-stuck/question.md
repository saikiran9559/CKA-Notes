# Q3: Pod stuck in Init forever

**Domain:** Troubleshooting | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Init Containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/) | [Debug Init Containers](https://kubernetes.io/docs/tasks/debug/debug-application/debug-init-containers/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (pod confirmed stuck in Init). Start your timer!`

## Task

The Deployment `webapp` in Namespace `project-boot` never gets past
`Init:0/1`. Its init container waits for a dependency to become
resolvable before letting the app start, which is by design; do NOT
remove or change the init container.

1. Read the init container's logs to see WHAT it waits for
2. Provide the missing piece: the dependency must point to the
   already running Deployment `config-api` in the same Namespace
   (port 80)
3. `webapp` must reach Running with its init container Completed

## Acceptance criteria

- [ ] The missing Service exists with the exact name the init container waits for, selecting the config-api Pods, with ready endpoints
- [ ] webapp Running, init container terminated with reason Completed
- [ ] webapp Deployment spec untouched

## Hints

<details><summary>Hint 1: logs of an INIT container</summary>
`k -n project-boot get pods` shows Init:0/1. Logs need the container
name: `k -n project-boot logs <pod> -c <init-name>` (names via
`k describe pod`). You will see nslookup failing for one specific
Service FQDN, over and over.
</details>

<details><summary>Hint 2: nothing to debug after that</summary>
Create the Service with that exact name for the config-api pods:
`k -n project-boot expose deployment config-api --name=<the-name> --port=80`.
DNS resolves on the next loop iteration, the init container exits 0,
the main container starts.
</details>
