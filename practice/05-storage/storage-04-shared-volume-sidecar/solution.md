# Scenario 04 walkthrough: emptyDir shared between containers

`solution.sh` runs the fix end to end; this file explains each step
and WHY every field in the YAML is the way it is.

## The mental model first

Containers in a pod share a network namespace but NOT a filesystem;
the only way two containers see the same files is a shared volume.
`emptyDir` is the stock answer: a scratch directory born empty with
the pod, living as long as the pod, needing zero PV/PVC machinery.
The wiring is always the same two-part dance: declare the volume
ONCE in `spec.volumes`, then mount it BY NAME in each container's
`volumeMounts`. The second thing this scenario drills is the shell
command form: `["sh", "-c", "<script>"]` is EXACTLY three array
items, with the whole script as ONE string.

## Step 1: write the pod with both containers and the shared volume

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: content-pod
  namespace: sharens
spec:
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "while true; do echo $(date) generated >> /data/out.log; sleep 2; done"]
    volumeMounts:
    - name: shared
      mountPath: /data
  - name: reader
    image: busybox:1.36
    command: ["sh", "-c", "tail -F /data/out.log"]
    volumeMounts:
    - name: shared
      mountPath: /data
  volumes:
  - name: shared
    emptyDir: {}
EOF
```

Field by field, as the task dictates:

- `volumes: - name: shared / emptyDir: {}`: the empty braces mean
  no sizeLimit and no medium, exactly what "no size, no medium"
  asks for. One declaration serves both containers.
- Both containers carry `volumeMounts` with the SAME volume name
  `shared` and the SAME `mountPath: /data`; matching names is what
  makes it one directory seen from two places.
- writer's command is the stock infinite-append loop; `>>` appends
  so the log grows, `sleep 2` matches "every 2 seconds".
- reader's `tail -F` follows the file and never exits, which keeps
  the container alive; a command that terminates would crash-loop
  the pod and never reach 2/2.

A practical build path on the exam: `kubectl run content-pod
--image=busybox:1.36 -n sharens --dry-run=client -o yaml --command
-- sh -c '<writer script>' > pod.yaml`, then duplicate the
container block for reader and add the volumes/mounts.

## Step 2: wait for both containers

```bash
kubectl wait --for=condition=Ready pod/content-pod -n sharens --timeout=120s
```

Expected: the pod reports READY 2/2. If one side shows
CrashLoopBackOff, the usual suspect is the command array: shell
form split into more than three items (e.g. `["sh", "-c", "tail",
"-F", ...]`) silently breaks, because only the third item is the
script.

## Step 3: prove the share through the reader's logs

```bash
sleep 4
kubectl logs content-pod -n sharens -c reader --tail=3
```

Expected: lines like `Wed Dec 24 10:00:01 UTC 2026 generated`.
This is the exact proof the question asks for: the WRITER produced
those lines into /data, and the READER's stdout shows them, so the
emptyDir really is one shared directory. The short sleep just gives
the writer a couple of 2-second cycles to emit something. `-c
reader` matters: with two containers, `kubectl logs` needs to be
told which one.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: pod Running 2/2, volume type emptyDir mounted at
/data in both containers, reader logs carrying writer lines.

## What to remember for the exam

- Sharing files between containers = one `volumes` entry plus a
  `volumeMounts` entry PER container, joined by the volume name.
- `emptyDir: {}` is the whole declaration for a plain scratch
  volume; it dies with the pod, which is fine for sidecar patterns.
- Shell command form is exactly three items:
  `["sh", "-c", "one single script string"]`. Splitting the script
  across items is the classic silent breaker.
- Long-running commands keep containers alive; `tail -F` and
  `while true; do ...; sleep N; done` are the two stock shapes.
- Multi-container pods need `-c <name>` on logs and exec; forgetting
  it costs time when kubectl refuses to guess.
