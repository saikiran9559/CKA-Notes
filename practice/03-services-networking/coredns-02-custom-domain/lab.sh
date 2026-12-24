#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# coredns/02-custom-domain - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: pristine-Corefile snapshot, target service, and
# a resolver pod. Writing the rewrite rule is the exercise.
set -euo pipefail

echo "🔧 Setting up coredns scenario 02..."

# idempotent reruns: restore pristine state if a previous run changed it
if [ -f /tmp/.coredns-orig-q2.yaml ]; then
  kubectl apply -f /tmp/.coredns-orig-q2.yaml >/dev/null
  kubectl rollout restart deploy/coredns -n kube-system >/dev/null
  kubectl rollout status deploy/coredns -n kube-system --timeout=120s >/dev/null
else
  kubectl get cm coredns -n kube-system -o yaml > /tmp/.coredns-orig-q2.yaml
fi

if kubectl get cm coredns -n kube-system -o jsonpath='{.data.Corefile}' | grep -q rewrite; then
  echo "❌ ERROR: Corefile already contains a rewrite; run "bash lab.sh cleanup" first."
  exit 1
fi

kubectl delete namespace dnstest --ignore-not-found 2>/dev/null || true
while kubectl get ns dnstest >/dev/null 2>&1; do sleep 2; done
kubectl create namespace dnstest
rm -f /root/coredns-backup.yaml

kubectl create deployment web --image=nginx:1.27 -n dnstest
kubectl expose deployment web --port=80 -n dnstest
kubectl run resolver -n dnstest --image=busybox:1.36 --command -- sleep 3600
kubectl rollout status deploy/web -n dnstest --timeout=120s
kubectl wait --for=condition=Ready pod/resolver -n dnstest --timeout=120s

# prove the fault: the custom name must NOT resolve yet
if kubectl exec resolver -n dnstest -- nslookup -timeout=3 web.dnstest.custom-domain >/dev/null 2>&1; then
  echo "❌ ERROR: web.dnstest.custom-domain already resolves; environment not clean."
  exit 1
fi

echo ""
echo "📋 Given: svc web in dnstest ($(kubectl get svc web -n dnstest -o jsonpath='{.spec.clusterIP}')), resolver pod"
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying coredns scenario 02 ==="

if [ -f /root/coredns-backup.yaml ]; then
  grep -q "Corefile" /root/coredns-backup.yaml \
    && ok "backup file present and is the ConfigMap" \
    || bad "backup file is not the coredns ConfigMap"
  grep -q "rewrite" /root/coredns-backup.yaml \
    && bad "backup contains the rewrite: taken AFTER the edit" \
    || ok "backup is pristine"
else
  bad "/root/coredns-backup.yaml missing"
fi

kubectl get cm coredns -n kube-system -o jsonpath='{.data.Corefile}' \
  | grep -q "rewrite name suffix .custom-domain .svc.cluster.local" \
  && ok "Corefile has the suffix rewrite" \
  || bad "Corefile missing 'rewrite name suffix .custom-domain .svc.cluster.local'"

WANT=$(kubectl get svc web -n dnstest -o jsonpath='{.spec.clusterIP}')
GOT=$(kubectl exec resolver -n dnstest -- nslookup -timeout=5 web.dnstest.custom-domain 2>/dev/null \
      | awk '/^Address/ && !/53/ {print $2}' | head -1)
[ -n "$GOT" ] && [ "$GOT" = "$WANT" ] \
  && ok "web.dnstest.custom-domain -> $GOT (matches ClusterIP)" \
  || bad "custom name resolves to '${GOT:-nothing}' (want $WANT); restarted coredns after the edit?"

kubectl exec resolver -n dnstest -- nslookup -timeout=5 kubernetes.default.svc.cluster.local >/dev/null 2>&1 \
  && ok "standard names still resolve" \
  || bad "kubernetes.default.svc.cluster.local broke: the rewrite damaged normal resolution"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: restores the pristine Corefile.
set -u
echo "🧹 Cleaning up coredns scenario 02..."
if [ -f /tmp/.coredns-orig-q2.yaml ]; then
  kubectl apply -f /tmp/.coredns-orig-q2.yaml >/dev/null 2>&1 || true
  kubectl rollout restart deploy/coredns -n kube-system 2>/dev/null || true
  rm -f /tmp/.coredns-orig-q2.yaml
  echo "   pristine Corefile restored"
fi
kubectl delete namespace dnstest --ignore-not-found 2>/dev/null || true
rm -f /root/coredns-backup.yaml
echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
