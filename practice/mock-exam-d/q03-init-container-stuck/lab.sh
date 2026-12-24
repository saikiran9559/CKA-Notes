#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q03-init-container-stuck - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q3: init container deadlock..."

kubectl create namespace project-boot --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy webapp config-api -n project-boot --ignore-not-found 2>/dev/null || true
kubectl delete svc config-service -n project-boot --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: config-api
  namespace: project-boot
spec:
  replicas: 1
  selector:
    matchLabels: {app: config-api}
  template:
    metadata:
      labels: {app: config-api}
    spec:
      containers:
      - name: api
        image: nginx:1-alpine
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: webapp
  namespace: project-boot
spec:
  replicas: 1
  selector:
    matchLabels: {app: webapp}
  template:
    metadata:
      labels: {app: webapp}
    spec:
      initContainers:
      - name: wait-for-config
        image: busybox:1.36
        command:
        - sh
        - -c
        - |
          until nslookup config-service.project-boot.svc.cluster.local; do
            echo "waiting for config-service.project-boot.svc.cluster.local to resolve..."
            sleep 2
          done
          echo "config-service resolved, starting app"
      containers:
      - name: web
        image: nginx:1-alpine
EOF

kubectl rollout status -n project-boot deploy/config-api --timeout=120s

# prove the fault: webapp pod must sit in Init
STUCK=""
for i in $(seq 1 20); do
  ST=$(kubectl get pods -n project-boot -l app=webapp --no-headers 2>/dev/null | awk '{print $3}')
  case "$ST" in Init:*|PodInitializing) STUCK=yes; break ;; esac
  sleep 3
done
if [ -z "$STUCK" ]; then
  echo "❌ ERROR: webapp is not stuck in Init; fault did not plant. Rerun setup."
  exit 1
fi

touch /tmp/.mockd-q03-setup
echo ""
kubectl get pods -n project-boot
echo ""
echo "✅ Environment ready (pod confirmed stuck in Init). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q3 ==="

check "Service config-service exists, selects config-api" \
  "$(jp svc config-service -n project-boot -o jsonpath='{.spec.selector.app}')" "config-api"
EP=$(kubectl get endpoints config-service -n project-boot -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
[ "$EP" -ge 1 ] && ok "config-service has ready endpoints" || bad "config-service has no endpoints"

POD=$(kubectl get pods -n project-boot -l app=webapp \
  -o jsonpath='{.items[?(@.status.phase=="Running")].metadata.name}' 2>/dev/null | awk '{print $1}')
if [ -n "$POD" ]; then
  ok "webapp pod Running"
  REASON=$(jp pod "$POD" -n project-boot -o jsonpath='{.status.initContainerStatuses[0].state.terminated.reason}')
  check "init container Completed" "$REASON" "Completed"
else
  bad "webapp pod not Running (still in Init?)"
fi

# deployment untouched: init container still present and unmodified
IC=$(jp deploy webapp -n project-boot -o jsonpath='{.spec.template.spec.initContainers[0].name}')
check "init container still in the spec" "$IC" "wait-for-config"
jp deploy webapp -n project-boot -o jsonpath='{.spec.template.spec.initContainers[0].command}' \
  | grep -q 'config-service.project-boot' \
  && ok "init command unmodified" \
  || bad "init container command was changed; the task forbade that"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q3..."
kubectl delete namespace project-boot --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockd-q03-setup || true
echo "✅ Q3 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
