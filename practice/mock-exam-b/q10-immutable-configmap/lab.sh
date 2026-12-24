#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q10-immutable-configmap - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q10: immutable ConfigMap..."

kubectl create namespace project-config --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy web -n project-config --ignore-not-found 2>/dev/null || true
kubectl delete cm app-config app-config-v2 -n project-config --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
  namespace: project-config
immutable: true
data:
  DB_HOST: db.staging.internal
  APP_MODE: production
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: project-config
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
        envFrom:
        - configMapRef:
            name: app-config
EOF

kubectl rollout status -n project-config deploy/web --timeout=120s

# prove the fault: an in-place edit must be rejected
if kubectl -n project-config patch cm app-config --type merge \
     -p '{"data":{"DB_HOST":"x"}}' >/dev/null 2>&1; then
  echo "❌ ERROR: ConfigMap was editable; immutability did not plant. Rerun setup."
  exit 1
fi

touch /tmp/.mockb-q10-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q10 ==="

check "app-config-v2 DB_HOST" "$(jp cm app-config-v2 -n project-config -o jsonpath='{.data.DB_HOST}')" "db.prod.internal"
check "app-config-v2 keeps APP_MODE" "$(jp cm app-config-v2 -n project-config -o jsonpath='{.data.APP_MODE}')" "production"
check "app-config-v2 immutable" "$(jp cm app-config-v2 -n project-config -o jsonpath='{.immutable}')" "true"

REF=$(jp deploy web -n project-config -o jsonpath='{.spec.template.spec.containers[0].envFrom[*].configMapRef.name}')
check "deployment envFrom points at app-config-v2" "$REF" "app-config-v2"
check "rollout complete" "$(jp deploy web -n project-config -o jsonpath='{.status.readyReplicas}')" "1"

if kubectl get cm app-config -n project-config >/dev/null 2>&1; then
  bad "old ConfigMap app-config still exists"
else
  ok "old ConfigMap app-config deleted"
fi

LIVE=$(kubectl -n project-config exec deploy/web -- sh -c 'echo $DB_HOST' 2>/dev/null)
check "live pod env DB_HOST" "$LIVE" "db.prod.internal"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q10..."
kubectl delete namespace project-config --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockb-q10-setup || true
echo "✅ Q10 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
