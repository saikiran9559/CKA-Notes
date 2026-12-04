# Q7: Three probes gate a Service

**Domain:** Workloads & Scheduling | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Configure Liveness, Readiness and Startup Probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Create a Pod `gatekeeper` (image `nginx:1-alpine`, label
`run=gatekeeper`) in Namespace `project-gate` with all three probe
types:

1. startupProbe: httpGet path `/` port 80, periodSeconds 2,
   failureThreshold 30
2. livenessProbe: httpGet path `/` port 80, periodSeconds 10
3. readinessProbe: exec command `cat /tmp/healthy`,
   periodSeconds 5
4. Create Service `gatekeeper-svc` (ClusterIP, port 80) selecting
   the Pod. The Pod will be Running but NOT Ready (the readiness
   file does not exist). Write the number of Service endpoints at
   this moment into `/opt/course/7/endpoints-before.txt`
5. Now make the Pod ready WITHOUT changing its spec, and confirm
   the Service gained the endpoint

## Acceptance criteria

- [ ] All three probes configured exactly as dictated
- [ ] `endpoints-before.txt` contains `0`
- [ ] Pod Ready afterwards, Service has 1 endpoint
- [ ] Pod was made ready via the readiness file, not by editing probes

## Hints

<details><summary>Hint 1: what each probe gates</summary>
startup: holds off the other probes until the app booted (30x2s
grace here). liveness: restart on failure. readiness: endpoint
membership ONLY, never restarts. A Running pod with failing
readiness is exactly "Running 0/1" and its Service shows no
endpoints.
</details>

<details><summary>Hint 2: flipping readiness at runtime</summary>
The probe checks a file, so create it:
`k -n project-gate exec gatekeeper -- touch /tmp/healthy`.
Within periodSeconds the pod turns 1/1 and the endpoint appears.
</details>
