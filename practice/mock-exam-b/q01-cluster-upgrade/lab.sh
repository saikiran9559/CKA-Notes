#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q01-cluster-upgrade - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

SSH="ssh -o StrictHostKeyChecking=no node01"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q1: cluster upgrade..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

CUR=$(kubeadm version -o short | tr -d 'v')        # e.g. 1.33.4
MAJ=$(echo "$CUR" | cut -d. -f1)
MIN=$(echo "$CUR" | cut -d. -f2)
NEXT="${MAJ}.$((MIN+1))"

echo "Current kubeadm: v${CUR}; probing pkgs.k8s.io for v${NEXT}..."
if ! curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${NEXT}/deb/Release.key" -o /tmp/.mockb-q01-release.key; then
  echo "❌ This playground already runs the newest published minor (v${MAJ}.${MIN})."
  echo "   No upgrade is possible here: SKIP Q1 and move on."
  exit 1
fi

setup_repo() {  # runs the repo setup commands on one node ($1 = "" local or ssh prefix)
  $1 mkdir -p /etc/apt/keyrings
  $1 rm -f /etc/apt/keyrings/kubernetes-next-apt-keyring.gpg
  $1 gpg --dearmor -o /etc/apt/keyrings/kubernetes-next-apt-keyring.gpg < /tmp/.mockb-q01-release.key
  echo "deb [signed-by=/etc/apt/keyrings/kubernetes-next-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v${NEXT}/deb/ /" \
    | $1 tee /etc/apt/sources.list.d/kubernetes-next.list >/dev/null
  $1 apt-get update -qq
}

setup_repo ""
# node01 needs the same repo for its kubeadm/kubelet packages
scp -o StrictHostKeyChecking=no /tmp/.mockb-q01-release.key node01:/tmp/.mockb-q01-release.key >/dev/null
setup_repo "$SSH"

TARGET=$(apt-cache madison kubeadm | awk '{print $3}' | grep "^${NEXT}\." | sort -V | tail -1)
if [ -z "$TARGET" ]; then
  echo "❌ ERROR: v${NEXT} repo added but no kubeadm package found; rerun setup."
  exit 1
fi
SEMVER=${TARGET%%-*}

mkdir -p /opt/course/1
echo "$SEMVER" > /opt/course/1/target-version
echo "$SEMVER" > /tmp/.mockb-q01-target

touch /tmp/.mockb-q01-setup
echo ""
echo "📋 Package example for apt: kubeadm='${TARGET}'"
echo "✅ Environment ready. Upgrade target: ${SEMVER}. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Q1 ==="

T=$(cat /tmp/.mockb-q01-target 2>/dev/null)
if [ -z "$T" ]; then
  bad "no recorded target (was setup run successfully?)"
else
  check "kubeadm on controlplane at v$T" "$(kubeadm version -o short 2>/dev/null)" "v$T"
  for N in controlplane node01; do
    check "$N kubelet at v$T" \
      "$(kubectl get node $N -o jsonpath='{.status.nodeInfo.kubeletVersion}' 2>/dev/null)" "v$T"
    READY=$(kubectl get node $N --no-headers 2>/dev/null | awk '{print $2}')
    check "$N Ready and schedulable" "$READY" "Ready"
  done
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q1..."
rm -f /etc/apt/sources.list.d/kubernetes-next.list \
      /etc/apt/keyrings/kubernetes-next-apt-keyring.gpg 2>/dev/null || true
$SSH 'rm -f /etc/apt/sources.list.d/kubernetes-next.list /etc/apt/keyrings/kubernetes-next-apt-keyring.gpg /tmp/.mockb-q01-release.key' 2>/dev/null || true
rm -rf /opt/course/1 || true
rm -f /tmp/.mockb-q01-setup /tmp/.mockb-q01-target /tmp/.mockb-q01-release.key || true
echo "ℹ️  an upgraded cluster stays upgraded; use a fresh playground to redo Q1."
echo "✅ Q1 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
