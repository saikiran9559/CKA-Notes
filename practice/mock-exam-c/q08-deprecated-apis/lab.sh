#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q08-deprecated-apis - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q8: legacy manifest..."

kubectl create namespace project-legacy --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy legacy-app -n project-legacy --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/8

cat > /opt/course/8/legacy-app.yaml <<'EOF'
apiVersion: extensions/v1beta1
kind: Deployment
metadata:
  name: legacy-app
  namespace: project-legacy
  labels:
    app: legacy-app
spec:
  replicas: 2
  template:
    metadata:
      labels:
        app: legacy-app
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
        ports:
        - containerPort: 80
EOF

# prove the fault: the file must NOT apply as-is
if kubectl apply -f /opt/course/8/legacy-app.yaml >/dev/null 2>&1; then
  echo "❌ ERROR: legacy manifest applied cleanly; fault did not plant. Rerun setup."
  kubectl delete deploy legacy-app -n project-legacy --ignore-not-found >/dev/null 2>&1
  exit 1
fi

touch /tmp/.mockc-q08-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q8 ==="

# the FILE must now be valid: re-apply it
if kubectl apply -f /opt/course/8/legacy-app.yaml >/dev/null 2>&1; then
  ok "legacy-app.yaml applies cleanly"
else
  bad "legacy-app.yaml still rejected by the apiserver"
fi
grep -q 'apiVersion: apps/v1' /opt/course/8/legacy-app.yaml \
  && ok "file uses apps/v1" || bad "file does not declare apps/v1"
grep -q 'selector:' /opt/course/8/legacy-app.yaml \
  && ok "file declares spec.selector" || bad "file lacks the required spec.selector"

D="deploy legacy-app -n project-legacy"
check "2 ready replicas" "$(jp $D -o jsonpath='{.status.readyReplicas}')" "2"
check "original image kept" "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1-alpine"
check "original label kept" "$(jp $D -o jsonpath='{.spec.template.metadata.labels.app}')" "legacy-app"
check "original port kept" "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].ports[0].containerPort}')" "80"
SEL=$(jp $D -o jsonpath='{.spec.selector.matchLabels.app}')
check "selector matches template labels" "$SEL" "legacy-app"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q8..."
kubectl delete namespace project-legacy --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/8 || true
rm -f /tmp/.mockc-q08-setup || true
echo "✅ Q8 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
