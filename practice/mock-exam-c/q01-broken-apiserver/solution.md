# Q1 walkthrough: kubectl is dead, fix the kube-apiserver

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

The kube-apiserver is a STATIC POD: the kubelet reads its manifest
from `/etc/kubernetes/manifests/kube-apiserver.yaml` and runs it
directly, with no apiserver involved. That is why it can start on an
empty cluster, and why kubectl is useless while it is down: kubectl
talks TO the apiserver. Debugging therefore drops one layer, to the
container runtime (`crictl`) and the log files the kubelet writes
under `/var/log/pods/`. The fix loop is also kubelet-driven: save
the manifest and the kubelet restarts the pod within seconds, no
systemctl, no kubectl apply.

## Step 1: confirm the symptom

```bash
kubectl get nodes
```

Expected: `The connection to the server ... was refused`. Every
kubectl command fails the same way, so the apiserver itself is the
patient. Stop using kubectl and go below it.

## Step 2: ask the container runtime what is happening

```bash
crictl ps -a | grep apiserver
```

Expected: a kube-apiserver container that keeps EXITING a few
seconds after creation (state Exited, recent CreatedAt, attempt
count climbing). The kubelet IS trying to start it; the binary
itself refuses to run. The reason is in the container's own logs.

## Step 3: read the container logs

```bash
crictl logs <container-id>
# or the file fallback, no container id needed:
cat /var/log/pods/kube-system_kube-apiserver*/kube-apiserver/*.log | tail
```

Expected last line:

```
Error: unknown flag: --authorization-modus
```

Root cause found: someone saved a typo into the manifest. An unknown
flag makes the binary exit immediately, the kubelet restarts it, it
exits again: a crash loop below kubectl's radar.

## Step 4: record the faulty line

The task wants the exact broken line in `/opt/course/1/fault.txt`
BEFORE you fix it:

```bash
grep 'authorization-modus' /etc/kubernetes/manifests/kube-apiserver.yaml > /opt/course/1/fault.txt
cat /opt/course/1/fault.txt
```

Expected: the single manifest line containing
`--authorization-modus=...`. Do this first; after the sed in the
next step the evidence is gone.

## Step 5: fix the manifest

```bash
sed -i 's|--authorization-modus=|--authorization-mode=|' /etc/kubernetes/manifests/kube-apiserver.yaml
```

The correct flag is `--authorization-mode`. Saving the file is the
whole deployment action: the kubelet watches the manifests directory
and recreates the static pod on its own.

## Step 6: wait for the apiserver to come back

```bash
for i in $(seq 1 40); do
  timeout 5 kubectl get nodes >/dev/null 2>&1 && break
  sleep 3
done
kubectl get nodes
kubectl -n kube-system get pods | grep kube-apiserver
```

Expected: after up to ~60s, `kubectl get nodes` answers and the
`kube-apiserver-controlplane` pod shows Running. Do not panic at a
few refused connections while it boots; watch
`crictl ps | grep apiserver` if you want live progress.

## Step 7: prove it

```bash
kubectl get nodes          # Ready nodes listed
cat /opt/course/1/fault.txt
bash lab.sh verify
```

## What to remember for the exam

- kubectl down means debug BELOW it: `crictl ps -a`, `crictl logs`,
  `/var/log/pods/kube-system_kube-apiserver*/`, and
  `journalctl -u kubelet` if no container exists at all.
- "Error: unknown flag" as the LAST log line = manifest typo; compare
  against the kube-apiserver reference docs.
- Static pods are managed by the kubelet from
  `/etc/kubernetes/manifests/`; edit + save IS the restart.
- Capture required evidence (the faulty line) BEFORE fixing; grep for
  the broken token, not the whole file.
- Give the apiserver up to a minute after the fix before concluding
  the edit failed.
