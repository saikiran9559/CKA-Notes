# Drill 3-2: Stuck at ContainerCreating, logs are empty

**Domain:** Troubleshooting | **Difficulty:** Easy-Medium | **Time:** ~8 min
**Quick Reference:** [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/) | [Distribute Credentials Securely Using Secrets](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Deployment `api` in Namespace `payments-api` shipped an hour ago and
has zero ready replicas. `kubectl logs` returns nothing usable; the
container never started.

1. Find out exactly why the pod is stuck (know WHERE this error
   lives: it is an EVENT, not a log line).
2. Write the name of the missing object exactly as the event names
   it to `/root/r3-2-missing.txt` (one line, e.g. `secret "x"`
   -> write `x`).
3. Fix it. The security team confirms the credentials in the cluster
   are correct and complete; the DEPLOYMENT has a typo. Do NOT
   create any new Secret.
4. The deployment must reach 1/1 ready.

## Acceptance criteria

- [ ] /root/r3-2-missing.txt names the object the event complains about
- [ ] deployment api is 1/1 ready
- [ ] no new Secret was created; the deployment reference was fixed

## Hints

<details><summary>Hint 1: the status-signature table</summary>
Learn the mapping; it points at the fix immediately:
missing ConfigMap/Secret in ENV = `CreateContainerConfigError`;
missing ConfigMap/Secret in a VOLUME = stuck `ContainerCreating`
with a `FailedMount` EVENT (`kubectl describe pod`, Events section:
"MountVolume.SetUp failed ... secret ... not found");
bad image = `ImagePullBackOff`; crashing process = `CrashLoopBackOff`.
Logs only exist for the LAST case.
</details>

<details><summary>Hint 2: closing it out</summary>
`kubectl get secrets -n payments-api` shows what actually exists;
compare with what the deployment's volume references
(`kubectl get deploy api -n payments-api -o yaml | grep -A3 secret`).
Fix with `kubectl edit deploy api -n payments-api` (or a patch); the
rollout replaces the stuck pod automatically.
</details>
