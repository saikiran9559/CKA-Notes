# Drill 6: The app that keeps dying with exit code 137

**Domain:** Troubleshooting | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [Assign Memory Resources to Containers](https://kubernetes.io/docs/tasks/configure-pod-container/assign-memory-resource/) | [Debug Running Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (OOM kills confirmed). Start your timer!`

## Task

Deployment `cache-warmer` in Namespace `project-mem` restarts
forever. The dev team swears the code is fine; it "just needs to
warm a ~200MB in-memory cache on boot".

1. Find out WHY the container is being killed (not just that it
   restarts). Write the termination REASON exactly as the API
   reports it into `/opt/course/r6/reason.txt`, and the exit code
   into `/opt/course/r6/exit-code.txt`
2. Fix the Deployment the right way for a 200MB working set:
   requests memory `256Mi`, limits memory `512Mi` (keep the
   existing cpu values untouched)
3. The pod must be Running and STAY running (restart counter not
   climbing anymore)

## Acceptance criteria

- [ ] reason.txt contains OOMKilled; exit-code.txt contains 137
- [ ] memory request 256Mi, limit 512Mi; cpu values unchanged
- [ ] Pod stable with restartCount no longer increasing

## Hints

<details><summary>Hint 1: where the kill reason lives</summary>
`k -n project-mem describe pod <pod>` -> "Last State: Terminated,
Reason: OOMKilled, Exit Code: 137". Or jsonpath:
`.status.containerStatuses[0].lastState.terminated.reason`.
137 = 128 + SIGKILL(9): the kernel's OOM killer, not a crash in
the app. Logs look innocent; that is the tell.
</details>

<details><summary>Hint 2: the honest fix</summary>
An app that genuinely needs ~200MB cannot live under a smaller
limit; raising the limit IS the fix (removing limits entirely is
the lazy non-answer and fails the check).
`k -n project-mem set resources deploy cache-warmer --requests=memory=256Mi --limits=memory=512Mi`
preserves the cpu fields.
</details>
