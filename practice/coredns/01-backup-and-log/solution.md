# Scenario 01 walkthrough: Back up the Corefile, then turn on query logging

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

CoreDNS's entire behavior is one text file, the Corefile, stored as
the only data key in the `coredns` ConfigMap in kube-system. Plugins
are just lines inside the `.:53 { ... }` server block; adding `log`
makes every query print to stdout. Two gotchas carry the grade:
first, the backup must be taken BEFORE the edit (a backup containing
your change is not a backup); second, CoreDNS reads the Corefile at
START only: the ConfigMap mount updates inside running pods, but the
process does not re-read it by default, so a rollout restart is a
required step, not a nicety.

## Step 1: backup FIRST

```bash
kubectl get cm coredns -n kube-system -o yaml > /root/coredns-backup.yaml
```

Expected: the file contains `kind: ConfigMap` and a `Corefile` key
with no `log` line. The verifier literally checks the backup is
pristine; taking it after the edit fails the task even though a file
exists. Backup before touching anything is the habit being graded.

## Step 2: add the log plugin to the Corefile

Interactively you would run `kubectl edit cm coredns -n kube-system`
and type `log` on its own line under `errors`, matching its
indentation. Scripted, the same edit is:

```bash
kubectl get cm coredns -n kube-system -o yaml \
  | sed '/^    errors$/a\    log' \
  | kubectl apply -f -
```

Expected: `configmap/coredns configured`. The 4-space indent matters
because the Corefile is a string inside YAML; `log` must sit inside
the `.:53 {` block at the same depth as `errors`. A misplaced line
makes CoreDNS crashloop on restart, which is exactly why step 1
exists.

## Step 3: restart CoreDNS gracefully

```bash
kubectl rollout restart deploy/coredns -n kube-system
kubectl rollout status deploy/coredns -n kube-system --timeout=120s
```

Expected: new pods roll in and go Ready. Without this, the live
ConfigMap says `log` but the running processes still use the old
config, and the proof in step 4 shows nothing. `rollout restart` is
the graceful path the task demands; deleting the Deployment is not.

## Step 4: generate a query and read it back

```bash
kubectl exec resolver -n dnslab -- nslookup kubernetes.default.svc.cluster.local
sleep 2
kubectl logs -n kube-system -l k8s-app=kube-dns --tail=10
```

Expected: the lookup succeeds, and the logs now contain query lines
ending in `NOERROR` (or `NXDOMAIN` for misses). The label selector
`k8s-app=kube-dns` grabs logs from all coredns pods at once; your
query may have landed on either replica.

## Step 5: prove it

```bash
bash lab.sh verify
```

Expected: four greens: pristine backup, `log` in the live Corefile,
coredns Ready, query lines in the logs.

## What to remember for the exam

- CoreDNS config = the `coredns` ConfigMap in kube-system, key
  `Corefile`; plugins are single lines inside `.:53 { ... }`.
- Backup BEFORE editing, always:
  `k get cm coredns -n kube-system -o yaml > backup.yaml`.
- CoreDNS does not live-reload the Corefile by default:
  `k rollout restart deploy/coredns -n kube-system` after every edit.
- Prove logging with a real query, then
  `k logs -l k8s-app=kube-dns -n kube-system`; look for NOERROR
  lines.
- If CoreDNS crashloops after your edit, you broke Corefile syntax:
  restore the backup and retry.
