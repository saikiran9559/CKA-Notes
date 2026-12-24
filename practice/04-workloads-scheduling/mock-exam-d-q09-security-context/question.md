# Q9: Pod hardened by securityContext

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Configure a Security Context for a Pod or Container](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Create a Pod `secure-runner` (image `busybox:1.36`, command
`sleep 1d`) in Namespace `project-sec`:

1. Pod-level securityContext: `runAsUser: 1000`,
   `runAsGroup: 3000`, `fsGroup: 2000`
2. Container-level securityContext:
   `allowPrivilegeEscalation: false` and
   `readOnlyRootFilesystem: true`
3. Because the root filesystem is read-only, mount an emptyDir
   volume named `work` at `/data` so the process still has a
   writable directory
4. Prove inside the Pod: `id` shows the dictated uid/gid/groups,
   writing to `/data` works, writing to `/tmp` fails

## Acceptance criteria

- [ ] Pod and container securityContext fields exactly as dictated
- [ ] `id` inside: uid=1000, gid=3000, groups include 2000
- [ ] `/data` writable (fsGroup applied), root fs read-only

## Hints

<details><summary>Hint 1: two levels</summary>
runAsUser/runAsGroup/fsGroup sit at `spec.securityContext` (pod
level, fsGroup ONLY exists there); allowPrivilegeEscalation and
readOnlyRootFilesystem are per-container under
`spec.containers[].securityContext`. Docs search
"security context".
</details>

<details><summary>Hint 2: what fsGroup actually does</summary>
Volumes get chgrp'ed to 2000 and the process gets 2000 as a
supplementary group, which is WHY /data is writable while uid 1000
owns nothing there. Test:
`k -n project-sec exec secure-runner -- sh -c 'id; touch /data/ok && echo data-ok; touch /tmp/x || echo tmp-blocked'`.
</details>
