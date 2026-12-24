#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q01-broken-apiserver - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
BACKUP=/tmp/.mockc-q01-apiserver.yaml.orig

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q1: broken kube-apiserver..."

if [ ! -f "$MANIFEST" ]; then
  echo "❌ ERROR: $MANIFEST not found; run on the controlplane."
  exit 1
fi

# rerun = reset: restore pristine copy first, then (re)plant
if [ -f "$BACKUP" ]; then
  cp "$BACKUP" "$MANIFEST"
  sleep 15
else
  cp "$MANIFEST" "$BACKUP"
fi

# the apiserver must be healthy before we break it
for i in $(seq 1 30); do
  kubectl get ns >/dev/null 2>&1 && break
  sleep 3
done
kubectl get ns >/dev/null 2>&1 || { echo "❌ ERROR: apiserver not healthy before planting."; exit 1; }

mkdir -p /opt/course/1
rm -f /opt/course/1/fault.txt

# plant: misspell a flag; unknown flags make the binary exit instantly
sed -i 's|--authorization-mode=|--authorization-modus=|' "$MANIFEST"
echo "$(grep -n 'authorization-modus' "$MANIFEST" | head -1)" > /tmp/.mockc-q01-faultline

# prove the fault: kubectl must stop answering (kubelet needs a moment)
DOWN=""
for i in $(seq 1 30); do
  if ! timeout 5 kubectl get ns >/dev/null 2>&1; then DOWN=yes; break; fi
  sleep 3
done
if [ -z "$DOWN" ]; then
  echo "❌ ERROR: apiserver still answering; fault did not land. Rerun setup."
  exit 1
fi

touch /tmp/.mockc-q01-setup
echo ""
echo "✅ Environment ready (apiserver confirmed down). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q1 ==="

if timeout 10 kubectl get nodes >/dev/null 2>&1; then
  ok "kubectl answers again"
else
  bad "kubectl still cannot reach the apiserver"
fi

if grep -q 'authorization-modus' "$MANIFEST" 2>/dev/null; then
  bad "the broken flag is still in the manifest"
else
  ok "broken flag removed from the manifest"
fi
grep -q 'authorization-mode=' "$MANIFEST" 2>/dev/null \
  && ok "authorization-mode flag restored" \
  || bad "authorization-mode flag missing entirely; apiserver runs without RBAC config"

APODS=$(kubectl -n kube-system get pods 2>/dev/null | grep kube-apiserver | grep -c Running)
[ "${APODS:-0}" -ge 1 ] && ok "kube-apiserver static pod Running" \
                        || bad "kube-apiserver pod not Running"

if [ -s /opt/course/1/fault.txt ] && grep -q 'authorization-modus' /opt/course/1/fault.txt; then
  ok "fault.txt names the faulty line"
else
  bad "fault.txt missing or does not contain the faulty flag line"
fi

for C in kube-scheduler kube-controller-manager etcd; do
  N=$(kubectl -n kube-system get pods 2>/dev/null | grep "$C" | grep -c Running)
  [ "${N:-0}" -ge 1 ] && ok "$C Running" || bad "$C not Running"
done

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q1..."
if [ -f "$BACKUP" ]; then
  cp "$BACKUP" "$MANIFEST" 2>/dev/null || true
  rm -f "$BACKUP"
  echo "⏳ pristine manifest restored; apiserver needs ~30s."
fi
rm -rf /opt/course/1 || true
rm -f /tmp/.mockc-q01-setup /tmp/.mockc-q01-faultline || true
echo "✅ Q1 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
