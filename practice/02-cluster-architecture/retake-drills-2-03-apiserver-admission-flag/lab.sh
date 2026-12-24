#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-2/03-apiserver-admission-flag - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
BACKUP=/tmp/kube-apiserver.r2-3.orig

wait_apiserver() {
  for _ in $(seq 1 45); do
    [ "$(kubectl get --raw /readyz 2>/dev/null)" = "ok" ] && return 0
    sleep 4
  done
  return 1
}

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 2-3: admission flag..."

[ -f "$MANIFEST" ] || { echo "❌ ERROR: no apiserver manifest; run on the controlplane."; exit 1; }

# restore pristine manifest first so reruns start clean
if [ -f "$BACKUP" ]; then
  cp "$BACKUP" "$MANIFEST"
  echo "⏳ restored pristine manifest; waiting for apiserver..."
  wait_apiserver || { echo "❌ ERROR: apiserver did not return after restore."; exit 1; }
else
  cp "$MANIFEST" "$BACKUP"
fi

kubectl delete ns auto-team --ignore-not-found --wait=true 2>/dev/null || true

# prove the starting state: plugin NOT enabled yet
grep -q 'NamespaceAutoProvision' "$MANIFEST" \
  && { echo "❌ ERROR: plugin already enabled; reset failed."; exit 1; }

touch /tmp/.r2-3-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 2-3 ==="

FLAG=$(grep -o -- '--enable-admission-plugins=[^ "]*' "$MANIFEST" 2>/dev/null | head -1)
echo "$FLAG" | grep -q 'NamespaceAutoProvision' \
  && ok "NamespaceAutoProvision on the flag" \
  || bad "NamespaceAutoProvision missing from --enable-admission-plugins"
echo "$FLAG" | grep -q 'NodeRestriction' \
  && ok "NodeRestriction still enabled (not dropped)" \
  || bad "NodeRestriction was dropped from the flag; keep existing plugins"

check "apiserver healthy (/readyz)" "$(kubectl get --raw /readyz 2>/dev/null)" "ok"

kubectl get ns auto-team >/dev/null 2>&1 \
  && ok "namespace auto-team exists (auto-provisioned)" \
  || bad "namespace auto-team missing"
READY=$(kubectl get deploy auto-web -n auto-team -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
check "deployment auto-web ready in auto-team" "$READY" "1"

# functional proof independent of the student's objects: reference a
# brand-new namespace; admission must create it on the fly
PROBE_NS="auto-probe-r23"
kubectl delete ns "$PROBE_NS" --ignore-not-found --wait=false >/dev/null 2>&1
sleep 2
if kubectl create configmap probe -n "$PROBE_NS" >/dev/null 2>&1; then
  ok "live probe: object creation auto-provisioned namespace $PROBE_NS"
  kubectl delete ns "$PROBE_NS" --ignore-not-found --wait=false >/dev/null 2>&1
else
  bad "live probe failed: creating into a nonexistent namespace still rejected"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 2-3..."
if [ -f "$BACKUP" ]; then
  cp "$BACKUP" "$MANIFEST" && rm -f "$BACKUP"
  echo "⏳ pristine manifest restored; waiting for apiserver..."
  wait_apiserver || echo "⚠️  apiserver slow to return; give it a minute."
fi
kubectl delete ns auto-team auto-probe-r23 --ignore-not-found 2>/dev/null || true
rm -f /tmp/.r2-3-setup || true
echo "✅ Drill 2-3 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
