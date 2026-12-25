# Q1 walkthrough: upgrade the cluster with kubeadm

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A kubeadm upgrade is two different procedures that share packages.
The FIRST controlplane node runs `kubeadm upgrade apply vX.Y.Z`,
which rewrites the static pod manifests for the control plane
components. Every other node, workers included, runs plain
`kubeadm upgrade node`, which only refreshes local kubelet config,
no version argument, no plan. The kubelet binary itself comes from
the OS package manager, so each node also needs the
unhold -> install -> hold dance for kubelet and kubectl, followed by
`systemctl daemon-reload` and a kubelet restart. Only one minor
version at a time, controlplane always first.

## Step 1: read the target and upgrade kubeadm on the controlplane

```bash
T=$(cat /opt/course/1/target-version)        # e.g. 1.34.3
PKG="${T}-*"

apt-mark unhold kubeadm || true
apt-get update -qq
apt-get install -y --allow-change-held-packages kubeadm="${PKG}"
apt-mark hold kubeadm
kubeadm version
```

Expected: `kubeadm version` prints the target version. The packages
are held on kubeadm clusters to prevent accidental upgrades, so
unhold first, re-hold after. Only kubeadm moves now; kubelet and
kubectl come later, after the control plane itself is upgraded.

## Step 2: plan and apply on the controlplane

```bash
kubeadm upgrade plan
kubeadm upgrade apply "v${T}" -y
```

Expected: the plan shows the current and target versions and ends
with the `kubeadm upgrade apply` line to run. Apply pulls the new
control plane images and swaps the static pod manifests one by one,
finishing with `SUCCESS! Your cluster was upgraded`. The API server
is now at the target version, but the kubelets are not yet.

## Step 3: drain, upgrade kubelet + kubectl, restart, uncordon

```bash
kubectl drain controlplane --ignore-daemonsets --delete-emptydir-data
apt-mark unhold kubelet kubectl || true
apt-get install -y --allow-change-held-packages kubelet="${PKG}" kubectl="${PKG}"
apt-mark hold kubelet kubectl
systemctl daemon-reload
systemctl restart kubelet
kubectl uncordon controlplane
```

Drain empties the node so the kubelet restart disrupts nothing.
`daemon-reload` matters: the package install can change the systemd
unit, and restarting without it keeps the old definition. Uncordon
or the node stays SchedulingDisabled and verification fails.

## Step 4: upgrade kubeadm on node01 and run upgrade node

```bash
ssh node01
apt-mark unhold kubeadm || true
apt-get update -qq
apt-get install -y --allow-change-held-packages kubeadm="${T}-*"
apt-mark hold kubeadm
kubeadm upgrade node
```

Expected: `kubeadm upgrade node` finishes with a note that the
kubelet config was upgraded. No version argument and no plan on a
worker: running `upgrade apply` here is the classic fail, it would
try to manage control plane components the node does not have.

## Step 5: drain node01 FROM the controlplane

```bash
exit    # back on controlplane
kubectl drain node01 --ignore-daemonsets --delete-emptydir-data --timeout=180s
```

The drain needs admin credentials, which live on the controlplane,
while the package commands need a shell ON node01. Mixing up where
each command runs is the second classic fail on this task.

## Step 6: kubelet + kubectl on node01, restart, uncordon

```bash
ssh node01
apt-mark unhold kubelet kubectl || true
apt-get install -y --allow-change-held-packages kubelet="${T}-*" kubectl="${T}-*"
apt-mark hold kubelet kubectl
systemctl daemon-reload
systemctl restart kubelet
exit
kubectl uncordon node01
```

After the kubelet restart, node01 re-registers with the new version.
Uncordon makes it schedulable again, satisfying the acceptance
criteria that both nodes are Ready AND schedulable.

## Step 7: prove it

```bash
kubectl wait --for=condition=Ready node/controlplane node/node01 --timeout=180s
kubectl get nodes          # both nodes Ready, VERSION = v<target>
bash lab.sh verify
```

## What to remember for the exam

- Controlplane: `kubeadm upgrade apply vX.Y.Z`. Workers:
  `kubeadm upgrade node`, no version, no plan. Never swap them.
- Package order per node: kubeadm first, upgrade command, THEN drain,
  THEN kubelet + kubectl, daemon-reload, restart kubelet, uncordon.
- `kubectl drain node01` runs on the controlplane; apt and systemctl
  run on node01 via ssh. Keep track of which shell you are in.
- Forgetting `systemctl daemon-reload` or the final uncordon are the
  two silent point-losers; both leave the cluster looking almost done.
- Copy the apt commands from the docs page verbatim, including the
  `'1.xx.x-*'` version pattern and the apt-mark hold/unhold pairs.
