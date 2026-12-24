#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# coredns/01-backup-and-log - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: snapshots the pristine Corefile (for cleanup
# AND for rerun resets), prepares a resolver pod.
set -euo pipefail

echo "🔧 Setting up coredns scenario 01..."

# idempotent reruns: restore pristine state if a previous run changed it
if [ -f /tmp/.coredns-orig-q1.yaml ]; then
  kubectl apply -f /tmp/.coredns-orig-q1.yaml >/dev/null
  kubectl rollout restart deploy/coredns -n kube-system >/dev/null
  kubectl rollout status deploy/coredns -n kube-system --timeout=120s >/dev/null
else
  kubectl get cm coredns -n kube-system -o yaml > /tmp/.coredns-orig-q1.yaml
fi

# guard: do not start from an already-logging Corefile
if kubectl get cm coredns -n kube-system -o jsonpath='{.data.Corefile}' | grep -qw log; then
  echo "❌ ERROR: Corefile already contains the log plugin; run "bash lab.sh cleanup" first."
  exit 1
fi

kubectl create namespace dnslab --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod resolver -n dnslab --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl run resolver -n dnslab --image=busybox:1.36 --command -- sleep 3600
kubectl wait --for=condition=Ready pod/resolver -n dnslab --timeout=120s
rm -f /root/coredns-backup.yaml

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying coredns scenario 01 ==="

if [ -f /root/coredns-backup.yaml ]; then
  grep -q "kind: ConfigMap" /root/coredns-backup.yaml && grep -q "Corefile" /root/coredns-backup.yaml \
    && ok "backup file is the coredns ConfigMap" \
    || bad "backup file exists but is not the ConfigMap YAML"
  if grep -qw log /root/coredns-backup.yaml; then
    bad "backup contains the log plugin: it was taken AFTER the edit"
  else
    ok "backup is pristine (no log plugin): taken before the edit"
  fi
else
  bad "/root/coredns-backup.yaml missing"
fi

kubectl get cm coredns -n kube-system -o jsonpath='{.data.Corefile}' | grep -qw log \
  && ok "live Corefile contains the log plugin" \
  || bad "live Corefile has no log plugin"

READY=$(kubectl get deploy coredns -n kube-system -o jsonpath='{.status.readyReplicas}')
[ "${READY:-0}" -ge 1 ] 2>/dev/null && ok "coredns Ready ($READY replicas)" \
  || bad "coredns not Ready (readyReplicas=$READY)"

# generate a query, then look for it in the logs
kubectl exec resolver -n dnslab -- nslookup -timeout=5 kubernetes.default.svc.cluster.local >/dev/null 2>&1 || true
sleep 2
if kubectl logs -n kube-system -l k8s-app=kube-dns --tail=50 2>/dev/null | grep -qE "NOERROR|NXDOMAIN"; then
  ok "coredns pods are logging queries"
else
  bad "no query lines in coredns logs (log plugin active? pods restarted AFTER the edit?)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup: restores the pristine Corefile.
set -u
echo "🧹 Cleaning up coredns scenario 01..."
if [ -f /tmp/.coredns-orig-q1.yaml ]; then
  kubectl apply -f /tmp/.coredns-orig-q1.yaml >/dev/null 2>&1 || true
  kubectl rollout restart deploy/coredns -n kube-system 2>/dev/null || true
  rm -f /tmp/.coredns-orig-q1.yaml
  echo "   pristine Corefile restored"
fi
kubectl delete namespace dnslab --ignore-not-found 2>/dev/null || true
rm -f /root/coredns-backup.yaml
echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
