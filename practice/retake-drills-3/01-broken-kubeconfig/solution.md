# Drill 3-1 walkthrough: the kubeconfig that lies twice

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A kubeconfig has three blocks: clusters (server URL + CA), users
(credentials), contexts (which user talks to which cluster). Each
broken field produces its OWN error class, and kubectl only reports
the FIRST blocker it hits. So the method is a loop: run the failing
command, fix exactly what the error names, run again. Never try to
spot every fault by reading raw YAML; the error messages are faster
and cannot be misread. `kubectl config set-*` edits the file in
place, which keeps the context name and structure intact, exactly
what the task demands.

## Step 1: run the failing command and READ the error

```bash
kubectl --kubeconfig /root/exam-config.yaml get nodes
```

Expected:

```
unable to read certificate-authority .../ca-wrong.crt: no such file or directory
```

Error class: a PATH inside the file points at a file that does not
exist. The real cluster CA on a kubeadm node is always
`/etc/kubernetes/pki/ca.crt`.

## Step 2: fix exactly that, in place

```bash
CFG=/root/exam-config.yaml
CLUSTER=$(kubectl --kubeconfig $CFG config view -o jsonpath='{.clusters[0].name}')
kubectl --kubeconfig $CFG config set-cluster "$CLUSTER" \
  --certificate-authority=/etc/kubernetes/pki/ca.crt
```

`set-cluster` rewrites just the CA field of that cluster entry; no
YAML surgery, no risk to the context name. Reading the cluster name
out of the file itself (instead of guessing) keeps this generic.

## Step 3: rerun; the next fault surfaces

```bash
kubectl --kubeconfig $CFG get nodes
```

Expected:

```
dial tcp ...:6553: connect: connection refused
```

Different error class: the CA now loads, kubectl reaches the network
layer, and nothing listens on port 6553. The server LINE is wrong.
This is why you rerun after every fix: fault 2 was invisible while
fault 1 blocked everything.

## Step 4: get the true server URL from a working reference

```bash
kubectl config view -o jsonpath='{.clusters[0].cluster.server}'
```

Expected: `https://<ip>:6443`. Your DEFAULT config (untouched, still
working) is the reference; you copy one VALUE from it, not the file.

```bash
REAL=$(kubectl config view -o jsonpath='{.clusters[0].cluster.server}')
kubectl --kubeconfig $CFG config set-cluster "$CLUSTER" --server="$REAL"
```

## Step 5: rerun until it works

```bash
kubectl --kubeconfig $CFG get nodes
```

Expected: the node list. No new error class appeared, so the file
had exactly two faults. Confirm the structure survived:

```bash
kubectl --kubeconfig $CFG config current-context   # exam-ctx
```

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green; `/root/.kube/config` was never touched.

## What to remember for the exam

- Fix-rerun-fix: kubectl reports only the first blocker; every fix
  can reveal a new error. Read each one fresh.
- Error classes map to fields: "no such file" = a path in the file
  (CA, client cert/key); "connection refused" = wrong server
  port/IP; "x509/certificate" = wrong CA content; "Unauthorized" =
  wrong credentials.
- `kubectl config set-cluster <name> --server=... 
  --certificate-authority=...` with `--kubeconfig <file>` edits
  in place without touching structure or context names.
- Steal the correct server URL from the working default config with
  `kubectl config view`; the CA on kubeadm clusters is
  `/etc/kubernetes/pki/ca.crt`.
- `kubectl --kubeconfig <f> config view` parses a broken file for
  you; it beats reading raw YAML.
