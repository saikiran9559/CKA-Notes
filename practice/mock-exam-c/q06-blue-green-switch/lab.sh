#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q06-blue-green-switch - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q6: blue-green..."

kubectl create namespace project-colors --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy web-green -n project-colors --ignore-not-found 2>/dev/null || true
kubectl delete deploy web-blue -n project-colors --ignore-not-found 2>/dev/null || true
kubectl delete svc web -n project-colors --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-blue
  namespace: project-colors
spec:
  replicas: 2
  selector:
    matchLabels: {app: web, version: blue}
  template:
    metadata:
      labels: {app: web, version: blue}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: project-colors
spec:
  selector:
    app: web
    version: blue
  ports:
  - port: 80
    targetPort: 80
EOF

kubectl rollout status -n project-colors deploy/web-blue --timeout=120s
kubectl get deploy web-blue -n project-colors -o jsonpath='{.metadata.uid}/{.metadata.generation}' \
  > /tmp/.mockc-q06-blue

# prove the starting state: service serves nginx
if ! kubectl run q6-pre-$RANDOM --rm -i --image=busybox:1.36 --restart=Never --quiet \
    -- wget -qO- -T 3 web.project-colors 2>/dev/null | grep -qi nginx; then
  echo "❌ ERROR: baseline service does not serve the nginx page; rerun setup."
  exit 1
fi

touch /tmp/.mockc-q06-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q6 ==="

G="deploy web-green -n project-colors"
check "web-green image httpd:2-alpine" "$(jp $G -o jsonpath='{.spec.template.spec.containers[0].image}')" "httpd:2-alpine"
check "web-green pod labels" "$(jp $G -o jsonpath='{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.version}')" "web/green"
check "web-green 2 ready" "$(jp $G -o jsonpath='{.status.readyReplicas}')" "2"

check "service selects version green" "$(jp svc web -n project-colors -o jsonpath='{.spec.selector.version}')" "green"

# endpoints must be exactly the green pod IPs
EP=$(kubectl get endpoints web -n project-colors -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | tr ' ' '\n' | sort)
GREEN=$(kubectl get pods -n project-colors -l version=green -o jsonpath='{.items[*].status.podIP}' 2>/dev/null | tr ' ' '\n' | sort)
if [ -n "$EP" ] && [ "$EP" = "$GREEN" ]; then
  ok "endpoints are exactly the green pod IPs"
else
  bad "endpoints do not match the green pods (eps: $(echo $EP), green: $(echo $GREEN))"
fi

BODY=$(kubectl run q6-v-$RANDOM --rm -i --image=busybox:1.36 --restart=Never --quiet \
  -- wget -qO- -T 3 web.project-colors 2>/dev/null)
echo "$BODY" | grep -qi 'It works' \
  && ok "service answers with the httpd page" \
  || bad "service does not return the httpd page (got: $(echo "$BODY" | head -1))"

check "web-blue untouched (uid/generation)" \
  "$(jp deploy web-blue -n project-colors -o jsonpath='{.metadata.uid}/{.metadata.generation}')" \
  "$(cat /tmp/.mockc-q06-blue 2>/dev/null)"
check "web-blue still 2 ready (rollback path alive)" \
  "$(jp deploy web-blue -n project-colors -o jsonpath='{.status.readyReplicas}')" "2"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q6..."
kubectl delete namespace project-colors --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockc-q06-setup /tmp/.mockc-q06-blue || true
echo "✅ Q6 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
