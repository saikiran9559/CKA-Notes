# Q13 walkthrough: wire up a private registry

`solution.sh` runs the fix end to end; this file explains each step
and WHY the ServiceAccount is the right attachment point.

## The mental model first

Pull credentials can be wired at two levels:

1. Per pod: `spec.imagePullSecrets` in every pod template. Explicit
   but repetitive, and someone always forgets one Deployment.
2. Per ServiceAccount: `imagePullSecrets` on the SA. Every NEW pod
   that uses that SA gets the secret copied into its own
   `spec.imagePullSecrets` at ADMISSION time, with nothing in the
   workload templates.

The task grades the second pattern, and grades the WIRING only: the
registry is offline, so ErrImagePull is expected and fine. The key
observable: the inherited secret shows up in pod.spec even though the
Deployment template never mentions it; that admission-time copy is
exactly what the verifier looks for. Inheritance only applies to pods
created AFTER the SA change, so ordering matters.

## Step 1: create the docker-registry Secret

```bash
kubectl -n project-registry create secret docker-registry regcred \
  --docker-server=registry.example.com \
  --docker-username=ci-bot \
  --docker-password=S3cr3t-CI-2026 \
  --docker-email=ci@example.com
```

Expected: `secret/regcred created`. The `docker-registry` secret type
produces `kubernetes.io/dockerconfigjson` with a `.dockercfg`-style
JSON inside; the kubelet feeds exactly this format to the container
runtime when pulling. Never build this secret as a generic secret by
hand; the imperative command gets the type and encoding right.

## Step 2: attach it to the default ServiceAccount

```bash
kubectl -n project-registry patch sa default \
  -p '{"imagePullSecrets":[{"name":"regcred"}]}'
```

Expected: `serviceaccount/default patched`. Note the field is
`imagePullSecrets` at the SA's TOP level (ServiceAccounts have no
spec), and it is a list of name references. Since every pod that
does not name a serviceAccountName uses `default`, this one patch
covers the whole namespace.

## Step 3: create the Deployment, AFTER the patch

```bash
kubectl -n project-registry create deployment private-app \
  --image=registry.example.com/team/app:1.0 --replicas=1
```

Expected: `deployment.apps/private-app created`. Order is deliberate:
the admission copy happens when a pod is CREATED, so creating the
Deployment after the SA patch means the very first pod inherits
`regcred`. If the pod had existed before the patch, it would keep its
old spec forever; the fix then is to delete the pod so the
ReplicaSet makes a fresh one. The Deployment itself contains NO
imagePullSecrets, which is exactly what the task demands.

## Step 4: show the inheritance on the pod

```bash
sleep 5
kubectl -n project-registry get pods
POD=$(kubectl -n project-registry get pods -l app=private-app -o jsonpath='{.items[0].metadata.name}')
echo "inherited pull secrets on the pod:"
kubectl -n project-registry get pod "$POD" -o jsonpath='{.spec.imagePullSecrets}{"\n"}'
```

Expected: the pod status is ErrImagePull or ImagePullBackOff (the
registry does not exist; this is the expected, graded-as-OK state),
and the jsonpath prints `[{"name":"regcred"}]`. That line is the
proof: the Deployment template has no pull secret, yet the pod spec
does, so the ServiceAccount admission wiring works. When the real
registry comes online, pulls start succeeding with no manifest
changes anywhere.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: secret type and credentials, SA listing regcred,
pod spec showing the inherited secret while the Deployment template
stays clean.

## What to remember for the exam

- `kubectl create secret docker-registry` with the four `--docker-*`
  flags is the only sane way to make a
  `kubernetes.io/dockerconfigjson` secret.
- Namespace-wide pull access = patch the SA:
  `kubectl patch sa default -p '{"imagePullSecrets":[{"name":"X"}]}'`;
  the field sits at the SA top level, not under a spec.
- SA inheritance is admission-time and forward-only: pods created
  before the patch never pick it up; delete them so the controller
  recreates.
- Proof of inheritance lives in `pod.spec.imagePullSecrets`, not in
  the Deployment; check the POD when a grader asks about wiring.
- ErrImagePull does not always mean broken wiring; read the task:
  sometimes only the configuration is graded.
