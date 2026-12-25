# Drill 1 walkthrough: install the Kubernetes packages from .deb files and configure the CRI

`solution.sh` runs the fix end to end; this file explains each step
and WHY each one must come before the next.

## The mental model first

A kubeadm node is built in a fixed order: kernel prerequisites, then
the container runtime, then crictl, then the Kubernetes packages,
then holds. Each layer only works if the one below it is right. The
current docs require exactly ONE sysctl (`net.ipv4.ip_forward`); the
old overlay/br_netfilter block left the docs around v1.30, so drill
what the docs show today. The single most expensive mistake is
forgetting `SystemdCgroup = true` in containerd's config: the kubelet
uses the systemd cgroup driver, containerd's generated default says
cgroupfs, and the mismatch breaks pods only AFTER init, when it is
hardest to trace back here.

## Step 1: kernel prerequisites, live and persisted

```bash
cat > /etc/sysctl.d/k8s.conf <<'EOF'
net.ipv4.ip_forward = 1
EOF
sysctl --system >/dev/null
sysctl net.ipv4.ip_forward
```

Expected: `net.ipv4.ip_forward = 1`. The file persists the setting
across reboots; `sysctl --system` applies it NOW. The grader checks
both, and so does real life: a value that is live but not persisted
dies on the first reboot.

## Step 2: install and configure containerd

```bash
apt-get update -qq
apt-get install -y containerd
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd
```

Expected: containerd active and enabled. The task demands the FULL
generated config (the verify step greps for the
`plugins."io.containerd` tables), because the runc options table that
carries `SystemdCgroup` only exists in the full default output, not
in a hand-written stub. The sed flips the one line that matters, and
the restart makes containerd actually read it.

## Step 3: point crictl at the runtime

```bash
cat > /etc/crictl.yaml <<'EOF'
runtime-endpoint: unix:///run/containerd/containerd.sock
image-endpoint: unix:///run/containerd/containerd.sock
EOF
crictl info >/dev/null && echo "crictl talks to containerd"
```

Expected: the echo prints, meaning `crictl info` exits 0. Without
this file crictl guesses at deprecated endpoints and spams warnings.
A working `crictl info` is also your proof that step 2 produced a
healthy runtime before you invest time in the package layer.

## Step 4: add the pkgs.k8s.io repo for the latest stable minor

```bash
STABLE=$(curl -Ls https://dl.k8s.io/release/stable.txt)        # e.g. v1.35.1
MINOR=$(echo "$STABLE" | sed 's/^v//' | cut -d. -f1,2)         # e.g. 1.35
echo "latest stable: $STABLE (repo minor v$MINOR)"

apt-get install -y apt-transport-https ca-certificates curl gpg
mkdir -p /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${MINOR}/deb/Release.key" \
  | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v${MINOR}/deb/ /" \
  > /etc/apt/sources.list.d/kubernetes.list
apt-get update -qq
```

Expected: apt update succeeds and lists the kubernetes repo. The repo
URL embeds the MINOR version, which is why stable.txt is resolved
first: installing from the default Ubuntu repo gives an ancient
kubeadm and fails the version check. These lines are verbatim on the
"Installing kubeadm" docs page; only the minor changes.

## Step 5: download the .debs, install with dpkg, hold

```bash
cd /opt/course/r1/debs
apt-get download kubeadm kubelet kubectl kubernetes-cni cri-tools
dpkg -i ./*.deb || apt-get install -f -y
dpkg -i ./*.deb 2>/dev/null || true     # settle ordering leftovers

apt-mark hold kubeadm kubelet kubectl
systemctl enable kubelet
```

Expected: dpkg may complain about dependency ordering on the first
pass; `apt-get install -f -y` settles it, and the second dpkg run
mops up anything deferred. `apt-get download` drops files into the
CURRENT directory, which is why the cd comes first: the grader looks
for `kubeadm_*.deb` and friends inside `/opt/course/r1/debs/`. The
hold freezes all three against surprise upgrades, exactly like before
a cluster upgrade. The kubelet is enabled but will crash-loop until
`kubeadm init` runs; that is expected and graded only as "enabled".

## Step 6: prove it

```bash
kubeadm version -o short
kubelet --version
kubectl version --client | head -1
bash lab.sh verify
```

Expected: all three binaries report the latest stable minor, and
verify shows every check green.

## What to remember for the exam

- The bootstrap order is fixed: kernel prereqs -> runtime -> crictl
  -> packages -> hold. Each step verifies the one before it.
- `SystemdCgroup = true` in `/etc/containerd/config.toml` is the
  most-forgotten line of the whole flow, and it breaks the cluster
  AFTER init, far away from the cause.
- Persist sysctls in `/etc/sysctl.d/` AND apply them live with
  `sysctl --system`; graders check both.
- The pkgs.k8s.io repo URL pins a MINOR version; resolve
  `https://dl.k8s.io/release/stable.txt` first when "latest stable"
  is demanded, and never install kube packages from the distro repo.
- `apt-get download` writes to the current directory; cd into the
  target first. `dpkg -i` plus `apt-get install -f -y` resolves
  ordering complaints.
