#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/05-etcd-root-cause - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

MANIFEST=/etc/kubernetes/manifests/etcd.yaml
BACKUP=/tmp/.retake-r5-etcd.yaml.orig

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 5: breaking the bottom of the stack..."

if [ ! -f "$MANIFEST" ]; then
  echo "❌ ERROR: $MANIFEST not found; run on the controlplane."
  exit 1
fi

# rerun = reset
if [ -f "$BACKUP" ]; then
  cp "$BACKUP" "$MANIFEST"
  sleep 20
else
  cp "$MANIFEST" "$BACKUP"
fi
for i in $(seq 1 30); do
  timeout 5 kubectl get ns >/dev/null 2>&1 && break
  sleep 3
done
timeout 5 kubectl get ns >/dev/null 2>&1 || { echo "❌ ERROR: cluster unhealthy before planting."; exit 1; }

mkdir -p /opt/course/r5
rm -f /opt/course/r5/root-cause.txt /opt/course/r5/fault.txt

# plant: point etcd's server cert at a non-existent file
sed -i 's|--cert-file=/etc/kubernetes/pki/etcd/server.crt|--cert-file=/etc/kubernetes/pki/etcd/server-prod.crt|' "$MANIFEST"

# prove: apiserver must stop answering (etcd gone -> apiserver follows)
DOWN=""
for i in $(seq 1 40); do
  if ! timeout 5 kubectl get ns >/dev/null 2>&1; then DOWN=yes; break; fi
  sleep 3
done
if [ -z "$DOWN" ]; then
  echo "❌ ERROR: apiserver still answering; fault did not land. Rerun setup."
  exit 1
fi

touch /tmp/.retake-r5-setup
echo ""
echo "✅ Environment ready (apiserver confirmed unreachable). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Drill 5 ==="

if timeout 10 kubectl get nodes >/dev/null 2>&1; then
  ok "kubectl answers again"
else
  bad "kubectl still cannot reach the apiserver"
fi

R=$(tr '[:upper:]' '[:lower:]' < /opt/course/r5/root-cause.txt 2>/dev/null)
case "$R" in
  *etcd*) ok "root-cause.txt names etcd" ;;
  *apiserver*|*api-server*) bad "root-cause.txt blames the apiserver; that was the symptom" ;;
  *) bad "root-cause.txt missing or does not name etcd" ;;
esac

grep -q 'server-prod.crt' /opt/course/r5/fault.txt 2>/dev/null \
  && ok "fault.txt holds the broken cert line" \
  || bad "fault.txt missing or lacks the faulty --cert-file line"

grep -q 'server-prod.crt' "$MANIFEST" 2>/dev/null \
  && bad "the wrong cert path is still in etcd.yaml" \
  || ok "etcd manifest fixed"

for C in etcd kube-apiserver; do
  N=$(kubectl -n kube-system get pods 2>/dev/null | grep "$C" | grep -c Running)
  [ "${N:-0}" -ge 1 ] && ok "$C Running" || bad "$C not Running"
done

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 5..."
if [ -f "$BACKUP" ]; then
  cp "$BACKUP" "$MANIFEST" 2>/dev/null || true
  rm -f "$BACKUP"
  echo "⏳ pristine etcd manifest restored; stack needs ~60s."
fi
rm -rf /opt/course/r5 || true
rm -f /tmp/.retake-r5-setup || true
echo "✅ Drill 5 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
