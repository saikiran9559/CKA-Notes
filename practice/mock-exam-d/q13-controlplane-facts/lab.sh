#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q13-controlplane-facts - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q13: control plane facts..."

if [ ! -f /etc/kubernetes/manifests/kube-apiserver.yaml ]; then
  echo "❌ ERROR: run on the controlplane."
  exit 1
fi

mkdir -p /opt/course/13
rm -f /opt/course/13/cluster-facts.txt

touch /tmp/.mockd-q13-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q13 ==="

F=/opt/course/13/cluster-facts.txt
if [ ! -s "$F" ]; then
  bad "$F missing or empty"
  echo ""; echo "=== $PASS passed, $FAIL failed ==="; return 1
fi

line(){ grep -i "^$1:" "$F" | head -1 | cut -d: -f2- | sed 's/^ *//;s/ *$//'; }

T_SVC=$(grep -o 'service-cluster-ip-range=[^ "]*' /etc/kubernetes/manifests/kube-apiserver.yaml | cut -d= -f2)
T_POD=$(kubectl get node node01 -o jsonpath='{.spec.podCIDR}' 2>/dev/null)
T_DATA=$(grep -o 'data-dir=[^ "]*' /etc/kubernetes/manifests/etcd.yaml | cut -d= -f2)
T_CCA=$(grep -o 'client-cert-auth=[^ "]*' /etc/kubernetes/manifests/etcd.yaml | head -1 | cut -d= -f2)
T_NAME=$(kubectl -n kube-system get cm kubeadm-config -o jsonpath='{.data.ClusterConfiguration}' 2>/dev/null \
  | grep '^clusterName:' | awk '{print $2}')

chkline(){ # key truth
  G=$(line "$1")
  if [ -n "$G" ] && [ "$G" = "$2" ]; then ok "$1: $G"
  else bad "$1 (got: '${G:-<missing>}', want: '$2')"; fi
}

chkline service-cidr "$T_SVC"
chkline node01-pod-cidr "$T_POD"
chkline etcd-data-dir "$T_DATA"
chkline etcd-client-cert-auth "$T_CCA"
chkline cluster-name "$T_NAME"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q13..."
rm -rf /opt/course/13 || true
rm -f /tmp/.mockd-q13-setup || true
echo "✅ Q13 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
