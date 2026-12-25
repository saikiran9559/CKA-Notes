# Drill 10 walkthrough: static Pod on the worker node

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A static Pod is a file, not an API object. The kubelet of ONE node
watches the directory named by `staticPodPath` in its own
`/var/lib/kubelet/config.yaml` and runs whatever manifests it finds
there. The API server only shows a read-only MIRROR of it, named
`<pod>-<node>` and owned by the Node object. Three consequences:
the manifest must be written ON the target node in THAT node's
configured directory (read it, do not guess); `kubectl delete` only
removes the mirror and the kubelet recreates it within seconds; the
only real delete is removing the file.

## Step 1: read staticPodPath from node01's own kubelet config

```bash
ssh -o StrictHostKeyChecking=no node01 'grep staticPodPath /var/lib/kubelet/config.yaml'
```

Expected:

```
staticPodPath: /etc/kubernetes/manifests
```

The task says "do not assume the manifest directory", and the
grader compares path.txt against the node's ACTUAL value, so the
controlplane's path proves nothing. Record what node01 says:

```bash
SPP=$(ssh -o StrictHostKeyChecking=no node01 'grep staticPodPath /var/lib/kubelet/config.yaml' | awk '{print $2}')
echo "$SPP" > /opt/course/r10/path.txt
```

## Step 2: write the manifest ON node01, in that directory

The kubelet that must run this Pod lives on node01, so the file
goes there, not on the controlplane:

```bash
ssh -o StrictHostKeyChecking=no node01 "cat > ${SPP}/node-watchdog.yaml" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: node-watchdog
  namespace: default
spec:
  containers:
  - name: watchdog
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date >> /tmp/watchdog.log; sleep 30; done"]
EOF
```

Every field is dictated: name `node-watchdog`, image `busybox:1.36`,
and the exact loop command. No nodeName, no scheduler hints: the
file's LOCATION already decides the node.

## Step 3: wait for the mirror pod

```bash
kubectl get pod node-watchdog-node01
kubectl wait --for=condition=Ready pod/node-watchdog-node01 --timeout=120s
kubectl get pod node-watchdog-node01 -o wide
```

Expected: `node-watchdog-node01   1/1   Running` on node01. The
suffix `-node01` is the kubelet appending its node name to the
mirror; you asked for `node-watchdog`, the API shows
`node-watchdog-node01`. Seeing the suffixed name confirms this is a
static Pod, which leads straight to the ownership question.

## Step 4: record the owner

```bash
kubectl get pod node-watchdog-node01 \
  -o jsonpath='{.metadata.ownerReferences[0].kind}' > /opt/course/r10/owner.txt
cat /opt/course/r10/owner.txt
```

Expected: `Node`. A Deployment pod says ReplicaSet here; a mirror
pod is owned by the Node object itself. That ownership is exactly
why the next step behaves the way it does.

## Step 5: prove self-healing with kubectl delete

```bash
kubectl delete pod node-watchdog-node01
sleep 10
kubectl get pod node-watchdog-node01
```

Expected: the delete "succeeds", then the pod is back Running with
a fresh UID. You only deleted the mirror; the kubelet still sees
the file in `${SPP}` and re-registers the pod. The verifier checks
precisely this: same name, different UID after a delete.

## Step 6: prove it

```bash
bash lab.sh verify
```

Expected: all checks green, including "mirror pod recreated by the
kubelet after delete".

## What to remember for the exam

- Static Pod recipe: ssh to the TARGET node, read `staticPodPath`
  from `/var/lib/kubelet/config.yaml`, drop the manifest there.
  Never assume `/etc/kubernetes/manifests`; read it.
- The API object is a mirror named `<pod>-<nodeName>`, with
  `ownerReferences[0].kind: Node`. That is the giveaway when a
  mystery pod "cannot be deleted".
- `kubectl delete` on a mirror pod is cosmetic; the kubelet
  recreates it. Removing the FILE on the node is the real delete.
- The manifest needs no nodeName or scheduler fields; file location
  equals placement.
