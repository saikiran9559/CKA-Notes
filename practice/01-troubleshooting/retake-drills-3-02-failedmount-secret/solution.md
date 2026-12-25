# Drill 3-2 walkthrough: stuck at ContainerCreating, logs empty

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

`ContainerCreating` means the pod SANDBOX cannot finish: volumes,
secrets, network. The container never started, so `kubectl logs` has
nothing to show; the answer lives in EVENTS. Burn in the signature
table: missing ConfigMap/Secret referenced in ENV =
`CreateContainerConfigError`; missing ConfigMap/Secret in a VOLUME =
stuck `ContainerCreating` with a `FailedMount` event; bad image =
`ImagePullBackOff`; crashing process = `CrashLoopBackOff`. Logs only
exist for the last one. And when a reference and a real object
disagree, fix the REFERENCE: the existing secret is the source of
truth, and creating a duplicate secret would "work" while leaving
two credential copies drifting apart.

## Step 1: see the state

```bash
kubectl get pods -n payments-api
```

Expected: the api pod `0/1`, STATUS `ContainerCreating`, for an
hour. A pod does not sit in ContainerCreating that long for any
healthy reason.

## Step 2: skip logs, go to events

```bash
kubectl logs -n payments-api deploy/api          # nothing usable
kubectl describe pod -n payments-api -l app=api | grep -A3 'FailedMount'
```

Expected event:

```
Warning  FailedMount  MountVolume.SetUp failed for volume "creds": secret "api-key" not found
```

The event names the missing object exactly: secret `api-key`.

## Step 3: record the evidence

```bash
echo "api-key" > /root/r3-2-missing.txt
```

Just the name, as the task's format demands.

## Step 4: compare the reference with reality

```bash
kubectl get secrets -n payments-api
kubectl get deploy api -n payments-api -o yaml | grep -B2 -A2 secretName
```

Expected: the namespace holds secret `api-keys` (plural!), the
deployment's volume references `api-key`. One letter. The security
team said the cluster-side credentials are correct, so the
deployment reference is the bug. Do NOT create a secret named
`api-key`; that is the classic wrong fix.

## Step 5: fix the deployment reference

```bash
kubectl patch deploy api -n payments-api --type=json -p '[
  {"op":"replace","path":"/spec/template/spec/volumes/0/secret/secretName","value":"api-keys"}]'
```

(`kubectl edit deploy api -n payments-api` and fixing the
`secretName` by hand is equivalent.) Changing the pod template
triggers a rollout; the stuck pod is replaced automatically, no
manual delete needed.

## Step 6: watch it come up

```bash
kubectl rollout status deploy/api -n payments-api --timeout=120s
kubectl get pods -n payments-api
```

Expected: `deployment "api" successfully rolled out`, pod `1/1
Running`. The new pod mounted `api-keys` without complaint.

## Step 7: prove it

```bash
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- ContainerCreating = sandbox problem = read EVENTS
  (`kubectl describe pod`), never logs; there is no container to log.
- Signature table: env reference missing =
  CreateContainerConfigError; volume reference missing =
  ContainerCreating + FailedMount; bad image = ImagePullBackOff;
  crashing app = CrashLoopBackOff (only this one has logs).
- When a name in a spec and a real object differ by a typo, fix the
  SPEC; creating a duplicate secret/configmap to match the typo
  leaves two drifting copies.
- `kubectl get secrets -n <ns>` next to the deployment's
  `secretName` reveals the typo in seconds.
- Editing the pod template rolls the deployment; the stuck pod is
  replaced for free.
