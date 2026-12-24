#!/usr/bin/env bash
# Drill 1 solution.
# This is the full "Installing kubeadm" + "Container Runtimes" docs
# flow, with the exam's .deb twist at the end. Memorize the ORDER:
#   kernel prereqs -> runtime -> crictl -> packages -> hold
# Trap ranking (what actually costs points):
#   1. SystemdCgroup=true forgotten (cluster breaks AFTER init)
#   2. sysctls applied but not persisted (or vice versa)
#   3. packages installed from the default Ubuntu repo (wrong/ancient
#      version) instead of pkgs.k8s.io
set -euo pipefail

############ 1. kernel prerequisites ############
# Current docs (Container Runtimes page) require ONLY ip_forward.
# The overlay/br_netfilter + bridge-nf-call block you see in older
# guides was dropped from the docs around v1.30: containerd loads
# overlay itself; br_netfilter only matters for bridge-based CNIs
# with iptables kube-proxy. The exam grades what its docs show.
cat > /etc/sysctl.d/k8s.conf <<'EOF'
net.ipv4.ip_forward = 1
EOF
sysctl --system >/dev/null
sysctl net.ipv4.ip_forward     # confirm: = 1

############ 2. containerd (the CRI) ############
apt-get update -qq
apt-get install -y containerd
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
# the one line that matters: kubelet uses the systemd cgroup driver
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

############ 3. crictl ############
cat > /etc/crictl.yaml <<'EOF'
runtime-endpoint: unix:///run/containerd/containerd.sock
image-endpoint: unix:///run/containerd/containerd.sock
EOF
crictl info >/dev/null && echo "crictl talks to containerd"

############ 4. kubernetes packages from .deb files ############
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

# the exam flavor: download .debs, install with dpkg
cd /opt/course/r1/debs
apt-get download kubeadm kubelet kubectl kubernetes-cni cri-tools
dpkg -i ./*.deb || apt-get install -f -y
dpkg -i ./*.deb 2>/dev/null || true     # settle ordering leftovers

apt-mark hold kubeadm kubelet kubectl
systemctl enable kubelet               # crash-loops until kubeadm init: expected

kubeadm version -o short
kubelet --version
kubectl version --client | head -1
echo "done; run: bash lab.sh verify"
