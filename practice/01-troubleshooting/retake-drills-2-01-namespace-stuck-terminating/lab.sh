#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-2/01-namespace-stuck-terminating - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

# reset helper: a previous stuck run can only be removed by clearing
# the finalizer first, exactly like the drill itself
force_reset_ns() {
  kubectl get ns old-app >/dev/null 2>&1 || return 0
  kubectl patch configmap release-lock -n old-app --type=merge \
    -p '{"metadata":{"finalizers":null}}' 2>/dev/null || true
  kubectl delete ns old-app --ignore-not-found --wait=true --timeout=60s 2>/dev/null || true
}

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 2-1: stuck namespace..."

force_reset_ns
rm -f /root/r2-1-blocker.txt

kubectl create namespace old-app
# a ConfigMap with a finalizer whose controller does not exist:
# deletion will hang forever until a human clears it
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: release-lock
  namespace: old-app
  finalizers:
  - example.com/release-guard
data:
  owner: team-legacy
EOF
kubectl create configmap app-settings -n old-app --from-literal=mode=prod

# the deletion that "someone" ran
kubectl delete namespace old-app --wait=false

# prove the fault: phase must reach Terminating and STAY there
STUCK=""
for _ in $(seq 1 15); do
  STUCK=$(kubectl get ns old-app -o jsonpath='{.status.phase}' 2>/dev/null || true)
  [ "$STUCK" = "Terminating" ] && break
  sleep 2
done
[ "$STUCK" = "Terminating" ] || { echo "❌ ERROR: namespace not stuck in Terminating; setup failed."; exit 1; }

touch /tmp/.r2-1-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Drill 2-1 ==="

BLOCKER=$(tr -d '[:space:]' < /root/r2-1-blocker.txt 2>/dev/null | tr 'A-Z' 'a-z')
case "$BLOCKER" in
  configmap/release-lock|configmaps/release-lock|cm/release-lock)
    ok "blocker identified: configmap/release-lock" ;;
  *)
    bad "blocker file wrong (got: '${BLOCKER:-<none>}', want: configmap/release-lock)" ;;
esac

GONE=1
for _ in $(seq 1 15); do
  kubectl get ns old-app >/dev/null 2>&1 || { GONE=0; break; }
  sleep 2
done
[ "$GONE" -eq 0 ] && ok "namespace old-app fully deleted" \
  || bad "namespace old-app still exists (phase: $(kubectl get ns old-app -o jsonpath='{.status.phase}' 2>/dev/null))"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 2-1..."
force_reset_ns
rm -f /root/r2-1-blocker.txt /tmp/.r2-1-setup || true
echo "✅ Drill 2-1 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
