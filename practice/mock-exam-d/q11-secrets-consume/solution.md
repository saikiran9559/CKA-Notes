# Q11 walkthrough: Secrets three ways: decode, mount, inject

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

There are exactly three ways you touch a Secret on the exam. READ:
the API stores every value base64-encoded under `.data`, so reading
is jsonpath plus `base64 -d` (stringData exists only at write time,
you never get it back). MOUNT: a secret volume materializes one FILE
per key under the mountPath, and `readOnly: true` goes on the
volumeMount. INJECT: `valueFrom.secretKeyRef` copies one key into an
env var. The behavioral difference worth knowing: mounted files are
updated when the Secret changes, env vars are snapshotted at
container start and never change. This task makes you do all three
against one pod.

## Step 1: decode the existing Secret

```bash
kubectl -n project-secure get secret db-creds \
  -o jsonpath='{.data.password}' | base64 -d > /opt/course/11/password.txt
cat /opt/course/11/password.txt; echo
```

Expected: the plain-text password printed and stored. Pull ONLY the
key you need with jsonpath; decoding the whole object invites
copy-paste mistakes. The trailing `echo` is cosmetic (decoded values
usually have no newline).

## Step 2: create the new Secret from a literal

```bash
kubectl -n project-secure create secret generic api-key \
  --from-literal=key=K8S-D-11-KEY
```

Expected: `secret/api-key created`. The key name inside the Secret
is `key`, which is what the secretKeyRef below must reference.

## Step 3: create the Pod consuming both Secrets

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: vault-client
  namespace: project-secure
spec:
  containers:
  - name: client
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
    env:
    - name: API_KEY
      valueFrom:
        secretKeyRef:
          name: api-key
          key: key
    volumeMounts:
    - name: creds
      mountPath: /etc/creds
      readOnly: true
  volumes:
  - name: creds
    secret:
      secretName: db-creds
EOF
```

Field by field:

- `env[].valueFrom.secretKeyRef` names the Secret (`api-key`) and the
  key inside it (`key`); getting either wrong leaves the pod stuck in
  `CreateContainerConfigError`.
- The volume pairs `volumes[].secret.secretName: db-creds` with a
  `volumeMounts[]` entry at `/etc/creds`; `readOnly: true` sits on
  the MOUNT, as dictated.
- Each key of db-creds becomes a file, so the `password` key appears
  as `/etc/creds/password`.

## Step 4: wait, then prove both paths inside

```bash
kubectl -n project-secure wait --for=condition=Ready pod/vault-client --timeout=120s
kubectl -n project-secure exec vault-client -- sh -c 'cat /etc/creds/password; echo; echo $API_KEY'
```

Expected: the decoded password (same value as step 1) followed by
`K8S-D-11-KEY`. The single quotes matter: they stop YOUR shell from
expanding `$API_KEY` locally; it must be expanded by the shell
inside the container where the env var actually exists.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: `password.txt`, the api-key Secret, the read-only
mount, the secretKeyRef env, and both values readable in the pod.

## What to remember for the exam

- Decode pattern: `get secret <s> -o jsonpath='{.data.<key>}' |
  base64 -d`; everything in `.data` is base64, always.
- Secret volume = one file per key under mountPath; `readOnly: true`
  belongs to the volumeMount entry.
- Env injection = `valueFrom.secretKeyRef` with both the Secret name
  and the key; wrong key -> CreateContainerConfigError, a message
  worth recognizing on sight.
- Mounted secret files update on change, env vars never do; if a
  question cares about rotation, the answer is a volume.
- When exec-ing to check an env var, single-quote the command so the
  remote shell, not yours, expands `$VAR`.
