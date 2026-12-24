#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q16-replica-canary - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q16: replica-ratio canary..."

kubectl create namespace project-canary --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy web-canary -n project-canary --ignore-not-found 2>/dev/null || true
kubectl delete deploy web-stable -n project-canary --ignore-not-found 2>/dev/null || true
kubectl delete svc web -n project-canary --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-stable
  namespace: project-canary
spec:
  replicas: 3
  selector:
    matchLabels: {app: web, track: stable}
  template:
    metadata:
      labels: {app: web, track: stable}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: project-canary
spec:
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
EOF

kubectl rollout status -n project-canary deploy/web-stable --timeout=120s
kubectl get deploy web-stable -n project-canary -o jsonpath='{.metadata.uid}/{.metadata.generation}' > /tmp/.mockd-q16-stable
kubectl get svc web -n project-canary -o jsonpath='{.metadata.resourceVersion}' >/dev/null  # exists
kubectl get svc web -n project-canary -o jsonpath='{.spec.selector}' > /tmp/.mockd-q16-svcsel

touch /tmp/.mockd-q16-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q16 ==="

C="deploy web-canary -n project-canary"
check "web-canary 1 ready" "$(jp $C -o jsonpath='{.status.readyReplicas}')" "1"
check "web-canary image httpd:2-alpine" "$(jp $C -o jsonpath='{.spec.template.spec.containers[0].image}')" "httpd:2-alpine"
check "pod labels app=web/track=canary" "$(jp $C -o jsonpath='{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.track}')" "web/canary"

EPN=$(kubectl get endpoints web -n project-canary -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
check "service balances over 4 endpoints" "$EPN" "4"
CIP=$(kubectl get pods -n project-canary -l track=canary -o jsonpath='{.items[0].status.podIP}' 2>/dev/null)
kubectl get endpoints web -n project-canary -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | grep -q "$CIP" \
  && ok "canary pod is among the endpoints" \
  || bad "canary pod IP not in the service endpoints"

check "web-stable untouched" \
  "$(jp deploy web-stable -n project-canary -o jsonpath='{.metadata.uid}/{.metadata.generation}')" \
  "$(cat /tmp/.mockd-q16-stable 2>/dev/null)"
check "service selector untouched" \
  "$(jp svc web -n project-canary -o jsonpath='{.spec.selector}')" \
  "$(cat /tmp/.mockd-q16-svcsel 2>/dev/null)"

OUT=$(kubectl run q16-v-$RANDOM --rm -i --image=busybox:1.36 --restart=Never --quiet \
  -- sh -c 'for i in $(seq 20); do wget -qO- -T2 web.project-canary 2>/dev/null; done' 2>/dev/null)
echo "$OUT" | grep -qi 'nginx' && echo "$OUT" | grep -qi 'It works' \
  && ok "both stable and canary responses observed through the service" \
  || bad "only one page type observed in 20 requests (canary not in rotation?)"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q16..."
kubectl delete namespace project-canary --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/16 2>/dev/null || true
rm -f /tmp/.mockd-q16-setup /tmp/.mockd-q16-stable /tmp/.mockd-q16-svcsel || true
echo "✅ Q16 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
