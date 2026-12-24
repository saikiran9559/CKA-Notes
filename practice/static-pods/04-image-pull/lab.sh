#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# static-pods/04-image-pull - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 04 setup: a tag that does not exist (local failure on any
# network: the registry answers, the tag is simply not there).
set -euo pipefail

echo "🔧 Setting up static-pods scenario 04..."

sudo rm -f /etc/kubernetes/manifests/proxy-static.yaml
sleep 3

sudo tee /etc/kubernetes/manifests/proxy-static.yaml >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: proxy-static
  namespace: default
spec:
  containers:
  - name: proxy
    image: nginx:1.27-nonexistent    # FAULT: tag does not exist
    ports:
    - containerPort: 80
EOF

echo "⏳ waiting for the pull failure to surface..."
POD="proxy-static-$(hostname)"
for i in $(seq 1 15); do
  REASON=$(kubectl get po "$POD" -o jsonpath='{.status.containerStatuses[0].state.waiting.reason}' 2>/dev/null || true)
  case "$REASON" in ErrImagePull|ImagePullBackOff) break;; esac
  sleep 4
done
case "${REASON:-}" in
  ErrImagePull|ImagePullBackOff) : ;;
  *) echo "❌ ERROR: expected a pull failure, got '${REASON:-none}'"; exit 1;;
esac

echo ""
kubectl get po "$POD"
echo ""
echo "✅ Environment ready (pull failure confirmed). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying static-pods scenario 04 ==="
POD="proxy-static-$(hostname)"

check "pod $POD Running" "$(kubectl get po "$POD" -o jsonpath='{.status.phase}' 2>/dev/null)" "Running"
check "image nginx:1.27" "$(kubectl get po "$POD" -o jsonpath='{.spec.containers[0].image}' 2>/dev/null)" "nginx:1.27"

READY=$(kubectl get po "$POD" -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
[ "$READY" = "true" ] && ok "container ready" || bad "container not ready"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup
set -u
echo "🧹 Cleaning up static-pods scenario 04..."
sudo rm -f /etc/kubernetes/manifests/proxy-static.yaml
echo "✅ Scenario 04 cleaned up (pod disappears in a few seconds)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
