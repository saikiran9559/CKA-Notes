# Drill 3 walkthrough: bring a reset worker back into the cluster

`solution.sh` runs the fix end to end; this file explains each step
and WHY each one follows from the previous one's output.

## The mental model first

A kubeadm join is mutual authentication in one line. The bootstrap
token lets the NODE authenticate TO the cluster; the
`discovery-token-ca-cert-hash` lets the node verify it is joining the
RIGHT cluster by pinning the CA public key. You never assemble these
pieces by hand: `kubeadm token create --print-join-command` mints a
fresh token AND prints the complete join line with endpoint, token,
and hash. The join itself is one command, run as root ON THE WORKER,
and the only common obstacle is debris from an incomplete earlier
reset.

## Step 1: build and record the join command on the controlplane

```bash
kubeadm token create --ttl 2h --print-join-command \
  > /opt/course/r3/join-command.sh
cat /opt/course/r3/join-command.sh
```

Expected: one line like

```
kubeadm join 172.30.1.2:6443 --token abcdef.0123456789abcdef --discovery-token-ca-cert-hash sha256:...
```

`--ttl 2h` satisfies the task's token lifetime requirement, and
`--print-join-command` saves you from separately fetching the CA hash
with openssl. The redirect writes it straight into the graded file;
the cat confirms the file actually holds a complete command before
you carry it to node01.

## Step 2: run the join on node01

```bash
SSH="ssh -o StrictHostKeyChecking=no node01"
$SSH "kubeadm reset -f >/dev/null 2>&1 || true; $(cat /opt/course/r3/join-command.sh)"
```

Expected: preflight checks, then "This node has joined the cluster".
The defensive `kubeadm reset -f` first is the key habit: the story
says node01 was reset during botched maintenance, and a half-done
reset leaves port 10250 bound or stale files in /etc/kubernetes/,
which makes the join preflight fail. Resetting again costs seconds
and clears every variant of that debris, so the join runs clean.

## Step 3: wait for node01 to turn Ready

```bash
kubectl wait --for=condition=Ready node/node01 --timeout=180s
```

Expected: the wait returns within roughly 30 to 60 seconds. node01
appears in `kubectl get nodes` immediately after the join but sits
NotReady until the CNI DaemonSet pod starts on the fresh member;
only then does the kubelet report the network as ready. Do not
debug anything during this window.

## Step 4: prove it schedules there

```bash
kubectl run rejoin-check --image=nginx:1-alpine \
  --overrides='{"spec":{"nodeSelector":{"kubernetes.io/hostname":"node01"}}}'
kubectl wait --for=condition=Ready pod/rejoin-check --timeout=120s
kubectl get pod rejoin-check -o wide
```

Expected: the pod Running with NODE showing node01. The task dictates
the pin via nodeSelector `kubernetes.io/hostname: node01`, and
`--overrides` injects that into `kubectl run`'s generated spec
without writing a YAML file. A Ready node that cannot actually run a
pod is still a failed task, so this is the real acceptance test.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: all checks green: join-command.sh holds a valid join with
token and CA hash, node01 Ready with kubelet active, rejoin-check
Running on node01.

## What to remember for the exam

- `kubeadm token create --print-join-command` on the controlplane is
  the one command that builds the whole join line; add `--ttl` when a
  lifetime is specified. Never reconstruct the CA hash by hand.
- The join runs as root ON THE WORKER, never on the controlplane.
- "port 10250 in use" or "file already exists" at join time means an
  incomplete reset: run `kubeadm reset -f` on the worker and rerun
  the join.
- A freshly joined node is NotReady until the CNI pod starts on it;
  give it 30 to 60 seconds before suspecting a problem.
- Token = node authenticates to the cluster;
  discovery-token-ca-cert-hash = node verifies the cluster. Knowing
  which direction each protects makes the flags memorable.
