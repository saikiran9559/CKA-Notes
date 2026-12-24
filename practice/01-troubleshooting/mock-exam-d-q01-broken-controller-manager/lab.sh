#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q01-broken-controller-manager - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

MANIFEST=/etc/kubernetes/manifests/kube-controller-manager.yaml
BACKUP=/tmp/.mockd-q01-kcm.yaml.orig

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q1: broken controller-manager..."

if [ ! -f "$MANIFEST" ]; then
  echo "❌ ERROR: $MANIFEST not found; run on the controlplane."
  exit 1
fi

# rerun = reset
if [ -f "$BACKUP" ]; then
  cp "$BACKUP" "$MANIFEST"
  sleep 15
else
  cp "$MANIFEST" "$BACKUP"
fi
kubectl delete ns project-factory --ignore-not-found --wait=true 2>/dev/null || true

# healthy before breaking
for i in $(seq 1 30); do
  kubectl -n kube-system get pods 2>/dev/null | grep kube-controller-manager | grep -q '1/1' && break
  sleep 3
done

mkdir -p /opt/course/1
rm -f /opt/course/1/component.txt

# plant: point every *kubeconfig flag at a non-existent file
sed -i 's|/etc/kubernetes/controller-manager.conf|/etc/kubernetes/controller-manager-prod.conf|g' "$MANIFEST"
sleep 10

kubectl create namespace project-factory
kubectl -n project-factory create deployment conveyor --image=nginx:1-alpine --replicas=2

# prove the fault: no ReplicaSet may appear
sleep 20
RS=$(kubectl -n project-factory get rs --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "$RS" != "0" ]; then
  echo "❌ ERROR: a ReplicaSet appeared; the controller-manager is still working. Rerun setup."
  exit 1
fi

touch /tmp/.mockd-q01-setup
echo ""
kubectl -n project-factory get deploy,rs,pods
echo ""
echo "✅ Environment ready (deployment confirmed stuck at 0). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Q1 ==="

if grep -qi 'kube-controller-manager\|controller-manager\|controller manager' /opt/course/1/component.txt 2>/dev/null; then
  ok "component.txt names the controller-manager"
else
  bad "component.txt missing or does not name the kube-controller-manager"
fi

if grep -q 'controller-manager-prod.conf' "$MANIFEST" 2>/dev/null; then
  bad "the wrong kubeconfig path is still in the manifest"
else
  ok "wrong kubeconfig path removed"
fi
N=$(grep -c '/etc/kubernetes/controller-manager.conf' "$MANIFEST" 2>/dev/null)
[ "${N:-0}" -ge 3 ] && ok "all kubeconfig flags point at controller-manager.conf again" \
                    || bad "only $N kubeconfig flag(s) corrected; the fault hit several"

KCM=$(kubectl -n kube-system get pods 2>/dev/null | grep kube-controller-manager | grep -c '1/1')
[ "${KCM:-0}" -ge 1 ] && ok "kube-controller-manager Running 1/1" \
                      || bad "kube-controller-manager not healthy"

check "conveyor 2/2 ready" \
  "$(kubectl -n project-factory get deploy conveyor -o jsonpath='{.status.readyReplicas}' 2>/dev/null)" "2"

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
  echo "⏳ pristine manifest restored; controller-manager needs ~30s."
fi
kubectl delete namespace project-factory --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/1 || true
rm -f /tmp/.mockd-q01-setup || true
echo "✅ Q1 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
