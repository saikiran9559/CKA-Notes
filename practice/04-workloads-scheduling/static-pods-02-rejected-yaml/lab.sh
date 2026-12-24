#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# static-pods/02-rejected-yaml - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: a manifest in the RIGHT directory whose YAML
# the kubelet rejects (string where an integer belongs).
set -euo pipefail

echo "🔧 Setting up static-pods scenario 02..."

sudo rm -f /etc/kubernetes/manifests/cache-static.yaml
sleep 3

sudo tee /etc/kubernetes/manifests/cache-static.yaml >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: cache-static
  namespace: default
spec:
  containers:
  - name: cache
    image: redis:7.2-alpine
    ports:
    - containerPort: "6379"
EOF
# FAULT: containerPort is a quoted STRING; the decoder wants an
# integer, so the kubelet logs an unmarshal error and drops the file.

# prove the fault: pod absent after the kubelet's scan interval
sleep 8
if kubectl get po "cache-static-$(hostname)" >/dev/null 2>&1; then
  echo "❌ ERROR: pod exists; fault did not land."
  exit 1
fi

echo ""
echo "✅ Environment ready (pod confirmed absent). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying static-pods scenario 02 ==="
POD="cache-static-$(hostname)"

check "pod $POD Running" "$(kubectl get po "$POD" -o jsonpath='{.status.phase}' 2>/dev/null)" "Running"

[ -f /etc/kubernetes/manifests/cache-static.yaml ] \
  && ok "manifest still in place" || bad "manifest missing from staticPodPath"

check "image redis:7.2-alpine" \
  "$(kubectl get po "$POD" -o jsonpath='{.spec.containers[0].image}' 2>/dev/null)" "redis:7.2-alpine"
check "containerPort 6379 (as an integer now)" \
  "$(kubectl get po "$POD" -o jsonpath='{.spec.containers[0].ports[0].containerPort}' 2>/dev/null)" "6379"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup
set -u
echo "🧹 Cleaning up static-pods scenario 02..."
sudo rm -f /etc/kubernetes/manifests/cache-static.yaml
echo "✅ Scenario 02 cleaned up (pod disappears in a few seconds)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
