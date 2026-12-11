#!/usr/bin/env bash
# retake-drills/01-deb-cri-setup - combined lab runner
# Runs on a PLAIN Ubuntu playground (no Kubernetes preinstalled).
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 1: bare machine check..."

if [ -f /etc/kubernetes/admin.conf ]; then
  echo "❌ ERROR: this machine already runs a kubeadm cluster."
  echo "   Use the PLAIN Ubuntu playground (killercoda.com/playgrounds -> Ubuntu)."
  exit 1
fi

mkdir -p /opt/course/r1/debs

touch /tmp/.retake-r1-setup
echo ""
echo "✅ Environment ready (bare machine confirmed). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 1 ==="

# 1. kernel prereqs
for M in overlay br_netfilter; do
  lsmod | grep -qw "$M" && ok "module $M loaded" || bad "module $M not loaded"
  grep -qw "$M" /etc/modules-load.d/k8s.conf 2>/dev/null \
    && ok "module $M persisted in modules-load.d" \
    || bad "module $M missing from /etc/modules-load.d/k8s.conf"
done
for S in net.bridge.bridge-nf-call-iptables net.bridge.bridge-nf-call-ip6tables net.ipv4.ip_forward; do
  check "sysctl $S=1 live" "$(sysctl -n $S 2>/dev/null)" "1"
  grep -q "$S" /etc/sysctl.d/k8s.conf 2>/dev/null \
    && ok "sysctl $S persisted" || bad "sysctl $S missing from /etc/sysctl.d/k8s.conf"
done

# 2. containerd
check "containerd active" "$(systemctl is-active containerd 2>/dev/null)" "active"
check "containerd enabled" "$(systemctl is-enabled containerd 2>/dev/null)" "enabled"
if grep -q 'SystemdCgroup = true' /etc/containerd/config.toml 2>/dev/null; then
  ok "SystemdCgroup = true in config.toml"
else
  bad "SystemdCgroup = true not set in /etc/containerd/config.toml"
fi
# the FULL default config carries the runc options table; a stub does not
grep -q 'plugins."io.containerd' /etc/containerd/config.toml 2>/dev/null \
  && ok "config.toml is the full generated config" \
  || bad "config.toml does not look like 'containerd config default' output"

# 3. crictl
grep -q 'containerd.sock' /etc/crictl.yaml 2>/dev/null \
  && ok "crictl.yaml points at the containerd socket" \
  || bad "/etc/crictl.yaml missing the containerd runtime-endpoint"
crictl info >/dev/null 2>&1 && ok "crictl info works" || bad "crictl info fails"

# 4. kubernetes packages from debs
STABLE_MINOR=$(curl -Ls --max-time 15 https://dl.k8s.io/release/stable.txt 2>/dev/null | sed 's/^v//' | cut -d. -f1,2)
REPO_MINOR=$(grep -rhoE 'core:/stable:/v[0-9]+\.[0-9]+' /etc/apt/sources.list.d/*.list 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+')
if [ -n "$REPO_MINOR" ]; then
  ok "pkgs.k8s.io repo configured (v$REPO_MINOR)"
  if [ -n "$STABLE_MINOR" ]; then
    check "repo minor is the latest stable" "$REPO_MINOR" "$STABLE_MINOR"
  fi
else
  bad "no pkgs.k8s.io apt repository configured"
fi

for B in kubeadm kubelet kubectl; do
  V=$($B version --client -o json 2>/dev/null | grep -o '"gitVersion": *"[^"]*"' | head -1 | grep -oE 'v[0-9]+\.[0-9]+' || $B version -o short 2>/dev/null | grep -oE 'v[0-9]+\.[0-9]+' | head -1)
  [ -n "$V" ] && [ "${V#v}" = "$REPO_MINOR" ] \
    && ok "$B installed at v$REPO_MINOR" \
    || bad "$B missing or wrong minor (got: '${V:-none}', want: v$REPO_MINOR)"
done
HOLDS=$(apt-mark showhold 2>/dev/null | grep -cE '^(kubeadm|kubelet|kubectl)$')
check "kubeadm/kubelet/kubectl held" "$HOLDS" "3"

DEBS=$(ls /opt/course/r1/debs/*.deb 2>/dev/null | wc -l | tr -d ' ')
if [ "$DEBS" -ge 3 ] && ls /opt/course/r1/debs/kubeadm_*.deb >/dev/null 2>&1 \
   && ls /opt/course/r1/debs/kubelet_*.deb >/dev/null 2>&1 \
   && ls /opt/course/r1/debs/kubectl_*.deb >/dev/null 2>&1; then
  ok ".deb files present in /opt/course/r1/debs/ ($DEBS files)"
else
  bad ".deb files for kubeadm/kubelet/kubectl not found in /opt/course/r1/debs/"
fi

check "kubelet service enabled" "$(systemctl is-enabled kubelet 2>/dev/null)" "enabled"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 1..."
echo "ℹ️  package installs are left in place: Drill 2 (kubeadm init) builds on them."
echo "   For a fully fresh run, start a new Ubuntu playground."
rm -f /tmp/.retake-r1-setup || true
echo "✅ Drill 1 cleanup done."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
