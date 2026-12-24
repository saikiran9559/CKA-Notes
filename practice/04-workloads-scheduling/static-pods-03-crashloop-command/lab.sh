#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# static-pods/03-crashloop-command - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 03 setup: valid manifest, instantly-exiting command.
set -euo pipefail

echo "🔧 Setting up static-pods scenario 03..."

sudo rm -f /etc/kubernetes/manifests/worker-static.yaml
sleep 3

sudo tee /etc/kubernetes/manifests/worker-static.yaml >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: worker-static
  namespace: default
spec:
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c", "echo starting worker; exit 2"]
EOF
# FAULT: the command exits immediately with code 2; restartPolicy
# of a static pod is Always, so it crash-loops.

echo "⏳ waiting for the crash loop to establish..."
POD="worker-static-$(hostname)"
for i in $(seq 1 15); do
  R=$(kubectl get po "$POD" -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null || echo 0)
  [ "${R:-0}" -ge 1 ] && break
  sleep 4
done
if [ "${R:-0}" -lt 1 ]; then
  echo "❌ ERROR: $POD not crash-looping; fault did not land."
  exit 1
fi

echo ""
kubectl get po "$POD"
echo ""
echo "✅ Environment ready (CrashLoopBackOff confirmed). Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying static-pods scenario 03 ==="
POD="worker-static-$(hostname)"

check "pod $POD Running" "$(kubectl get po "$POD" -o jsonpath='{.status.phase}' 2>/dev/null)" "Running"
check "image still busybox:1.36" "$(kubectl get po "$POD" -o jsonpath='{.spec.containers[0].image}' 2>/dev/null)" "busybox:1.36"

# stability: restart count must not climb across a 15s window
R1=$(kubectl get po "$POD" -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null)
sleep 15
R2=$(kubectl get po "$POD" -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null)
[ -n "$R1" ] && [ "$R1" = "$R2" ] \
  && ok "restart count stable ($R2): the loop is broken" \
  || bad "still restarting (was $R1, now $R2)"

if kubectl get po "$POD" -o jsonpath='{.spec.containers[0].command}' 2>/dev/null | grep -q "exit"; then
  bad "command still contains the exit"
else
  ok "command replaced with a keep-alive shape"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup
set -u
echo "🧹 Cleaning up static-pods scenario 03..."
sudo rm -f /etc/kubernetes/manifests/worker-static.yaml
echo "✅ Scenario 03 cleaned up (pod disappears in a few seconds)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
