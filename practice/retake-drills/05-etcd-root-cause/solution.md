# Drill 5 walkthrough: kubectl dead, etcd guilty

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

When kubectl cannot reach the apiserver, the apiserver LOOKS like
the broken component, but it may only be the loudest victim. The
control plane is a chain: kubectl -> apiserver -> etcd. The rule
that solves this drill: a component complaining about its OWN files
or config is the root cause; a component complaining about
CONNECTIONS to someone else is a downstream victim. With the
apiserver down you lose kubectl entirely, so the tools are crictl
and the raw container logs under `/var/log/pods/`; static pod
manifests in `/etc/kubernetes/manifests/` are where the fix lands,
and the kubelet applies any edit automatically.

## Step 1: confirm the symptom

```bash
kubectl get nodes
```

Expected: `The connection to the server ... was refused`. kubectl is
useless from here on; switch to node-level tools.

## Step 2: see which containers are cycling

```bash
crictl ps -a | grep -E 'etcd|apiserver'
```

Expected: BOTH kube-apiserver and etcd show recent exits and
restarts. Two suspects; do not touch either yet. The logs decide
which one is cause and which is effect.

## Step 3: read the apiserver log

```bash
cat /var/log/pods/kube-system_kube-apiserver*/kube-apiserver/*.log | tail
```

Expected:

```
transport: Error while dialing: ... 127.0.0.1:2379: connect: connection refused
```

Port 2379 is etcd. The apiserver is complaining about a CONNECTION
to something else: that is a symptom, not the disease. Follow the
chain one layer down.

## Step 4: read the etcd log

```bash
cat /var/log/pods/kube-system_etcd*/etcd/*.log | tail
```

Expected:

```
open /etc/kubernetes/pki/etcd/server-prod.crt: no such file or directory
```

etcd is complaining about its OWN file: root cause found. Record it:

```bash
echo "etcd" > /opt/course/r5/root-cause.txt
```

## Step 5: capture the faulty manifest line

```bash
grep 'server-prod.crt' /etc/kubernetes/manifests/etcd.yaml > /opt/course/r5/fault.txt
cat /opt/course/r5/fault.txt
```

Expected:

```
    - --cert-file=/etc/kubernetes/pki/etcd/server-prod.crt
```

Compare against what actually exists: `ls /etc/kubernetes/pki/etcd/`
shows `server.crt`, not `server-prod.crt`. The flag points at a file
nobody ever created.

## Step 6: fix the manifest

```bash
sed -i 's|--cert-file=/etc/kubernetes/pki/etcd/server-prod.crt|--cert-file=/etc/kubernetes/pki/etcd/server.crt|' \
  /etc/kubernetes/manifests/etcd.yaml
```

No restart command needed: etcd is a static pod, the kubelet watches
the manifests directory and recreates it on save. The apiserver then
stops crashing on its own once etcd answers on 2379.

## Step 7: wait and prove it

```bash
for i in $(seq 1 45); do
  timeout 5 kubectl get nodes >/dev/null 2>&1 && break
  sleep 3
done
kubectl get nodes
kubectl -n kube-system get pods | grep -E 'etcd|apiserver'
bash lab.sh verify
```

Expected: within ~90s kubectl answers, both etcd and kube-apiserver
show Running, and verify is all green. Patience matters here;
restarting the apiserver manually ten times changes nothing while
etcd is still down.

## What to remember for the exam

- Diagnose bottom-up: "connection refused to 127.0.0.1:2379" in the
  apiserver log always means "go read the etcd log next".
- Own-file errors (no such file, bad flag, permission denied) mark
  the root cause; connection errors mark victims.
- No kubectl means crictl plus `/var/log/pods/<ns>_<pod>*/
  <container>/*.log`; those logs survive the container's death.
- Static pod fixes go in `/etc/kubernetes/manifests/`; saving the
  file IS the restart. Give the chain 60-90s to heal upward.
- Verify each flag path in a manifest against `ls` of the actual
  directory; typos in cert paths are a favorite exam fault.
