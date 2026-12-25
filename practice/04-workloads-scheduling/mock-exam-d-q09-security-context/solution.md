# Q9 walkthrough: Pod hardened by securityContext

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

securityContext exists at TWO levels and the graded knowledge is
which field lives where. Pod level (`spec.securityContext`) carries
`runAsUser`, `runAsGroup`, and `fsGroup`; fsGroup exists ONLY there,
because it acts on volumes, not on a single container: it chgrp's
every applicable volume to that group and adds the group to the
process's supplementary groups. Container level
(`spec.containers[].securityContext`) carries
`allowPrivilegeEscalation` and `readOnlyRootFilesystem`. A read-only
root filesystem locks EVERYTHING including /tmp, so the production
pattern is to pair it with an explicit writable emptyDir mount; that
pairing is the third thing this task teaches.

## Step 1: write the Pod with fields at the right levels

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-runner
  namespace: project-sec
spec:
  securityContext:
    runAsUser: 1000
    runAsGroup: 3000
    fsGroup: 2000
  containers:
  - name: runner
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
    volumeMounts:
    - name: work
      mountPath: /data
  volumes:
  - name: work
    emptyDir: {}
EOF
```

Field by field:

- `runAsUser: 1000` / `runAsGroup: 3000`: the main process runs as
  uid 1000, gid 3000 instead of root.
- `fsGroup: 2000` at POD level: the emptyDir gets group 2000 and the
  process gets 2000 as a supplementary group. Put fsGroup in the
  container securityContext and the API server rejects the manifest;
  that is the classic trap.
- `allowPrivilegeEscalation: false` and `readOnlyRootFilesystem:
  true` at CONTAINER level, exactly as dictated.
- The `work` emptyDir mounted at `/data` is the writable escape
  hatch the task requires because the root fs is read-only.

## Step 2: wait for Ready

```bash
kubectl -n project-sec wait --for=condition=Ready pod/secure-runner --timeout=120s
```

Expected: `pod/secure-runner condition met`. If the pod crash-loops
here, the usual cause is a process that needs to write somewhere the
read-only root fs now blocks; `sleep` writes nothing, so it starts
clean.

## Step 3: prove all three effects from inside

```bash
kubectl -n project-sec exec secure-runner -- sh -c \
  'id; touch /data/ok && echo "/data writable"; touch /tmp/x 2>/dev/null || echo "/tmp read-only"'
```

Expected:

```
uid=1000 gid=3000 groups=2000,3000
/data writable
/tmp read-only
```

Read the `id` line against the spec: uid 1000 is runAsUser, gid 3000
is runAsGroup, and 2000 in groups is fsGroup doing its supplementary
group half. `/data` is writable even though uid 1000 owns nothing
there, because fsGroup chgrp'ed the volume to 2000. `/tmp` fails
because readOnlyRootFilesystem really does mean the WHOLE root fs.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: both securityContext blocks exactly as dictated,
the id output, and the writable /data versus read-only root fs.

## What to remember for the exam

- Field placement: runAsUser, runAsGroup, fsGroup at POD level;
  allowPrivilegeEscalation, readOnlyRootFilesystem (and capabilities)
  at CONTAINER level. fsGroup at container level is invalid.
- fsGroup does two things: chgrp volumes to that gid AND add it as a
  supplementary group; that is why `id` shows it under groups.
- readOnlyRootFilesystem locks /tmp too; always pair it with an
  emptyDir mounted wherever the app must write.
- Verify securityContext work with one exec: `id` plus a touch in
  each location; the output maps one-to-one to the spec fields.
- Container-level settings override pod-level ones where both exist;
  put shared identity at pod level, per-container hardening below.
