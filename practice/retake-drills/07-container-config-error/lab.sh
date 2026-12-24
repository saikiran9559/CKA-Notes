#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/07-container-config-error - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 7: missing ConfigMap reference..."

kubectl create namespace project-bill --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy billing -n project-bill --ignore-not-found 2>/dev/null || true
kubectl delete cm billing-config -n project-bill --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/r7
rm -f /opt/course/r7/missing.txt

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing
  namespace: project-bill
spec:
  replicas: 2
  selector:
    matchLabels: {app: billing}
  template:
    metadata:
      labels: {app: billing}
    spec:
      containers:
      - name: billing
        image: nginx:1-alpine
        envFrom:
        - configMapRef:
            name: billing-config
EOF

kubectl get deploy billing -n project-bill -o jsonpath='{.metadata.generation}' > /tmp/.retake-r7-gen

# prove the fault
BROKEN=""
for i in $(seq 1 20); do
  kubectl get pods -n project-bill --no-headers 2>/dev/null | grep -q 'CreateContainerConfigError' \
    && { BROKEN=yes; break; }
  sleep 3
done
if [ -z "$BROKEN" ]; then
  echo "❌ ERROR: CreateContainerConfigError did not appear; rerun setup."
  exit 1
fi

touch /tmp/.retake-r7-setup
echo ""
kubectl get pods -n project-bill
echo ""
echo "✅ Environment ready (CreateContainerConfigError confirmed). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 7 ==="

grep -q 'billing-config' /opt/course/r7/missing.txt 2>/dev/null \
  && ok "missing.txt names billing-config" \
  || bad "missing.txt missing or does not name the ConfigMap"

check "CURRENCY=EUR" "$(jp cm billing-config -n project-bill -o jsonpath='{.data.CURRENCY}')" "EUR"
check "ROUNDING=bankers" "$(jp cm billing-config -n project-bill -o jsonpath='{.data.ROUNDING}')" "bankers"

check "Deployment untouched (generation)" \
  "$(jp deploy billing -n project-bill -o jsonpath='{.metadata.generation}')" \
  "$(cat /tmp/.retake-r7-gen 2>/dev/null)"
check "2/2 ready" "$(jp deploy billing -n project-bill -o jsonpath='{.status.readyReplicas}')" "2"

LIVE=$(kubectl -n project-bill exec deploy/billing -- sh -c 'echo $CURRENCY' 2>/dev/null)
check "env visible in a live pod" "$LIVE" "EUR"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 7..."
kubectl delete namespace project-bill --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/r7 || true
rm -f /tmp/.retake-r7-setup /tmp/.retake-r7-gen || true
echo "✅ Drill 7 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
