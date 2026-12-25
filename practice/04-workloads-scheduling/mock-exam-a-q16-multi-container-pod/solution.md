# Q16 walkthrough: multi-container Pod with a shared emptyDir

`solution.sh` runs the build end to end; this file explains each step
and WHY every dictated field looks the way it does.

## The mental model first

This is a pure build task with three classic ingredients. First, the
volume: "not persisted and not shared with other Pods" is the exact
definition of `emptyDir`, a scratch directory that lives and dies
with the Pod and is visible to every container in it. Second, the
downward API: a container learns its own node name through
`valueFrom.fieldRef.fieldPath: spec.nodeName`, never through a
hardcoded value, because the scheduler decides the node, not you.
Third, the writer/reader pair: two containers mounting the same
volume see each other's files instantly, which is what makes
`c2` writing and `c3` tailing the same `date.log` work.

## Step 1: scaffold the YAML

```bash
kubectl run multi-container-playground --image=nginx:1-alpine \
  --dry-run=client -o yaml > 16.yaml
```

Expected: a one-container Pod skeleton. You never type a full Pod
spec from zero in the exam; generate the skeleton, then add the two
busybox containers, the volume, and the env var.

## Step 2: complete and apply the manifest

This is what solution.sh applies:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: multi-container-playground
  namespace: default
spec:
  containers:
  - name: c1
    image: nginx:1-alpine
    env:
    - name: MY_NODE_NAME
      valueFrom:
        fieldRef:
          fieldPath: spec.nodeName     # downward API, never hardcode
    volumeMounts:
    - name: vol
      mountPath: /vol
  - name: c2
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date >> /vol/date.log; sleep 1; done"]
    volumeMounts:
    - name: vol
      mountPath: /vol
  - name: c3
    image: busybox:1.36
    command: ["sh", "-c", "tail -f /vol/date.log"]
    volumeMounts:
    - name: vol
      mountPath: /vol
  volumes:
  - name: vol
    emptyDir: {}
```

Field by field:
- `emptyDir: {}` satisfies "not persisted, not shared with other
  Pods"; a PVC or hostPath would violate both requirements.
- Every container carries the same `volumeMounts` entry; the task
  says mounted into EACH container, and c1 missing the mount is an
  easy point to lose.
- `MY_NODE_NAME` uses `fieldRef: spec.nodeName`. A hardcoded node
  name fails the moment the scheduler picks the other node.
- c2 and c3 need `sh -c` because the while loop and redirection are
  shell syntax, not an executable.
- Both busybox containers run forever (loop, tail -f), so the Pod
  stays Running instead of CrashLooping on completed commands.

Apply it:

```bash
kubectl apply -f 16.yaml
kubectl wait --for=condition=Ready pod/multi-container-playground --timeout=120s
```

Expected: `pod/multi-container-playground created`, then condition
met with 3/3 containers ready.

## Step 3: check the env var in c1

```bash
kubectl exec multi-container-playground -c c1 -- sh -c 'echo MY_NODE_NAME=$MY_NODE_NAME'
```

Expected: `MY_NODE_NAME=<node name>`, matching
`kubectl get pod multi-container-playground -o wide`. The `-c c1`
matters; exec without it picks the first container, which happens to
be c1 here, but be explicit in multi-container pods.

## Step 4: check the shared volume through c3's logs

```bash
kubectl logs multi-container-playground -c c3 --tail=3
```

Expected: fresh date lines, one per second. This single command
proves the whole chain: c2 writes into the emptyDir, c3 reads the
same file, so the volume is genuinely shared.

## Step 5: prove it

```bash
bash lab.sh verify
```

The verifier checks the 3/3 Pod, the container names and images, the
emptyDir mounted in all three containers, the env var against the
actual node, and fresh dates in c3's logs.

## What to remember for the exam

- "Not persisted, not shared with other Pods" always translates to
  `emptyDir: {}`; it is the default answer for intra-Pod sharing.
- Node name, Pod name, namespace, Pod IP as env vars = downward API
  `valueFrom.fieldRef`; the doc page is "Expose Pod Information to
  Containers". Never hardcode scheduler decisions.
- Shell constructs (loops, `>>`, pipes) need
  `command: ["sh", "-c", "..."]`; a bare command list cannot redirect.
- In multi-container pods, always pass `-c <name>` to exec and logs.
- Scaffold with `kubectl run --dry-run=client -o yaml`, then edit;
  do not hand-write Pod boilerplate.
