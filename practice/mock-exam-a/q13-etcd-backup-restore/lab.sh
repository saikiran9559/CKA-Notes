#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q13-etcd-backup-restore - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q13: etcd backup + restore..."

mkdir -p /opt/course/13
rm -f /opt/course/13/etcd-version /opt/course/13/etcd-backup.db

kubectl create namespace project-bern --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy backup-target -n project-bern --ignore-not-found 2>/dev/null || true

kubectl create deploy backup-target -n project-bern \
  --image=nginx:1-alpine --replicas=1
kubectl rollout status -n project-bern deploy/backup-target --timeout=120s

# the original UID is the restore proof: a recreated deployment gets
# a fresh UID, only a genuine etcd restore brings this one back
kubectl get deploy backup-target -n project-bern -o jsonpath='{.metadata.uid}' \
  > /tmp/.mock-q13-uid

if ! command -v etcdctl >/dev/null 2>&1; then
  echo "⚠️  etcdctl not on PATH; use it from the etcd pod or install etcd-client."
fi

touch /tmp/.mock-q13-setup
echo ""
echo "📋 Deployment backup-target created (UID recorded)."
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q13 ==="

if [ -s /opt/course/13/etcd-version ] && grep -qi 'etcdctl version' /opt/course/13/etcd-version; then
  ok "/opt/course/13/etcd-version holds etcdctl version output"
else
  bad "/opt/course/13/etcd-version missing or not etcdctl version output"
fi

if [ -s /opt/course/13/etcd-backup.db ]; then
  if command -v etcdutl >/dev/null 2>&1; then
    etcdutl snapshot status /opt/course/13/etcd-backup.db >/dev/null 2>&1 \
      && ok "etcd-backup.db is a valid snapshot (etcdutl status)" \
      || bad "etcd-backup.db exists but etcdutl cannot read it"
  else
    SZ=$(stat -c %s /opt/course/13/etcd-backup.db 2>/dev/null || echo 0)
    [ "$SZ" -gt 100000 ] && ok "etcd-backup.db exists ($SZ bytes)" \
                         || bad "etcd-backup.db suspiciously small ($SZ bytes)"
  fi
else
  bad "/opt/course/13/etcd-backup.db missing or empty"
fi

# cluster healthy?
if kubectl get nodes >/dev/null 2>&1; then
  ok "apiserver answering"
else
  bad "apiserver not answering; etcd restore left the cluster broken"
fi

UID_NOW=$(kubectl get deploy backup-target -n project-bern -o jsonpath='{.metadata.uid}' 2>/dev/null)
UID_ORIG=$(cat /tmp/.mock-q13-uid 2>/dev/null)
if [ -z "$UID_NOW" ]; then
  bad "Deployment backup-target does not exist; restore it from the snapshot"
elif [ "$UID_NOW" = "$UID_ORIG" ]; then
  ok "backup-target is back with its ORIGINAL UID (real restore)"
else
  bad "backup-target exists but with a NEW UID; it was recreated, not restored"
fi

READY=$(kubectl get deploy backup-target -n project-bern -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
[ "$READY" = "1" ] && ok "backup-target has 1 ready replica" \
                   || bad "backup-target not ready (readyReplicas: '${READY:-<none>}')"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q13..."
kubectl delete namespace project-bern --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/13 || true
rm -f /tmp/.mock-q13-uid /tmp/.mock-q13-setup || true
echo "ℹ️  restored data dirs (e.g. /var/lib/etcd-backup) are left in place;"
echo "   the running etcd may be using one. A fresh playground resets all."
echo "✅ Q13 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
