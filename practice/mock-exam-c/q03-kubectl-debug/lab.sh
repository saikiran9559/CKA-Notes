#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q03-kubectl-debug - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q3: ephemeral container debugging..."

kubectl create namespace project-shield --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod secure-app -n project-shield --ignore-not-found --force --grace-period=0 2>/dev/null || true
mkdir -p /opt/course/3
rm -f /opt/course/3/pid1.txt

# pause image: no shell, no coreutils; exec is genuinely impossible
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-app
  namespace: project-shield
spec:
  containers:
  - name: app
    image: registry.k8s.io/pause:3.10
EOF

kubectl wait --for=condition=Ready pod/secure-app -n project-shield --timeout=120s
kubectl get pod secure-app -n project-shield -o jsonpath='{.metadata.uid}' > /tmp/.mockc-q03-uid

# prove the fault: exec must fail (no shell in the image)
if kubectl -n project-shield exec secure-app -- sh -c 'echo x' >/dev/null 2>&1; then
  echo "❌ ERROR: exec unexpectedly works; wrong image? Rerun setup."
  exit 1
fi

touch /tmp/.mockc-q03-setup
echo ""
echo "✅ Environment ready (exec confirmed impossible). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q3 ==="

check "pod still Running" "$(jp pod secure-app -n project-shield -o jsonpath='{.status.phase}')" "Running"
check "pod untouched (same UID)" \
  "$(jp pod secure-app -n project-shield -o jsonpath='{.metadata.uid}')" \
  "$(cat /tmp/.mockc-q03-uid 2>/dev/null)"

EC=$(jp pod secure-app -n project-shield -o jsonpath='{.spec.ephemeralContainers[?(@.name=="debugger")].name}')
check "ephemeral container debugger present" "$EC" "debugger"
TGT=$(jp pod secure-app -n project-shield -o jsonpath='{.spec.ephemeralContainers[?(@.name=="debugger")].targetContainerName}')
check "debugger targets container app" "$TGT" "app"
ST=$(jp pod secure-app -n project-shield -o jsonpath='{.status.ephemeralContainerStatuses[?(@.name=="debugger")].name}')
check "debugger appears in pod status" "$ST" "debugger"

GOT=$(tr -d '[:space:]' < /opt/course/3/pid1.txt 2>/dev/null)
check "pid1.txt holds the PID 1 binary name" "$GOT" "pause"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q3..."
kubectl delete namespace project-shield --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/3 || true
rm -f /tmp/.mockc-q03-setup /tmp/.mockc-q03-uid || true
echo "✅ Q3 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
