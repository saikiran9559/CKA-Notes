# Q2: CrashLoopBackOff forensics

**Domain:** Troubleshooting | **Weight:** 7% | **Time:** ~10 min
**Quick Reference:** [Debug Running Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/) | [Determine the Reason for Pod Failure](https://kubernetes.io/docs/tasks/debug/debug-application/determine-reason-pod-failure/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (CrashLoopBackOff confirmed). Start your timer!`

## Task

The Deployment `payment` in Namespace `project-pay` is crash
looping. The app team is on holiday; you fix it from the logs
alone.

1. Extract the application's FATAL error line from the container
   logs and write it (the full line) into
   `/opt/course/2/fatal.txt`
2. The error names a missing environment variable. Set it directly
   on the Deployment with the value `tok-live-4242`
3. All replicas must be Running and stay up (no restarts
   accumulating on the fixed Pods)

## Acceptance criteria

- [ ] `fatal.txt` holds the FATAL log line
- [ ] Deployment has the env var with the dictated value
- [ ] 2/2 Pods Running without further restarts

## Hints

<details><summary>Hint 1: logs of a crashing container</summary>
`k -n project-pay logs deploy/payment` shows the last (crashed)
attempt. If the container is mid-restart, add `--previous` to read
the last TERMINATED attempt. `k describe pod` shows Last State:
Terminated, Exit Code 1 and the restart count climbing.
</details>

<details><summary>Hint 2: setting the env var fast</summary>
`k -n project-pay set env deploy/payment NAME=value` patches the
template and rolls out in one step (or edit the deployment). The
variable name is in the FATAL line itself.
</details>
