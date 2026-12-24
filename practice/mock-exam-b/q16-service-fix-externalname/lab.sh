#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q16-service-fix-externalname - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q16: dead service + ExternalName..."

kubectl create namespace project-portal --dry-run=client -o yaml | kubectl apply -f -
kubectl delete svc portal-svc legacy-db -n project-portal --ignore-not-found 2>/dev/null || true
kubectl delete deploy portal-api -n project-portal --ignore-not-found 2>/dev/null || true
kubectl delete pod portal-client -n project-portal --ignore-not-found --force --grace-period=0 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: portal-api
  namespace: project-portal
spec:
  replicas: 2
  selector:
    matchLabels: {app: portal-api}
  template:
    metadata:
      labels: {app: portal-api}
    spec:
      containers:
      - name: api
        image: nginx:1-alpine
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: portal-svc
  namespace: project-portal
spec:
  selector:
    app: portal-apii        # FAULT 1: label typo
  ports:
  - port: 80
    targetPort: 8080        # FAULT 2: nginx listens on 80
---
apiVersion: v1
kind: Pod
metadata:
  name: portal-client
  namespace: project-portal
spec:
  containers:
  - name: client
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
EOF

kubectl rollout status -n project-portal deploy/portal-api --timeout=120s
kubectl wait --for=condition=Ready pod/portal-client -n project-portal --timeout=120s

# record deployment generation+uid: it must stay untouched
kubectl get deploy portal-api -n project-portal \
  -o jsonpath='{.metadata.uid}/{.metadata.generation}' > /tmp/.mockb-q16-deploy

# prove the fault: no endpoints, wget fails
EP=$(kubectl get endpoints portal-svc -n project-portal -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null)
if [ -n "$EP" ]; then
  echo "❌ ERROR: portal-svc unexpectedly has endpoints; rerun setup."
  exit 1
fi

touch /tmp/.mockb-q16-setup
echo ""
echo "✅ Environment ready (service confirmed dead). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q16 ==="

EPN=$(kubectl get endpoints portal-svc -n project-portal \
  -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
[ "$EPN" -ge 1 ] && ok "portal-svc has $EPN endpoint(s)" || bad "portal-svc still has no endpoints"

if kubectl -n project-portal exec portal-client -- wget -qO- -T 2 portal-svc 2>/dev/null | grep -qi nginx; then
  ok "portal-client reaches portal-svc:80"
else
  bad "portal-client still cannot fetch from portal-svc"
fi

check "Deployment untouched (uid/generation)" \
  "$(jp deploy portal-api -n project-portal -o jsonpath='{.metadata.uid}/{.metadata.generation}')" \
  "$(cat /tmp/.mockb-q16-deploy 2>/dev/null)"

check "legacy-db type ExternalName" "$(jp svc legacy-db -n project-portal -o jsonpath='{.spec.type}')" "ExternalName"
check "legacy-db externalName" "$(jp svc legacy-db -n project-portal -o jsonpath='{.spec.externalName}')" "db.legacy.example.com"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q16..."
kubectl delete namespace project-portal --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockb-q16-setup /tmp/.mockb-q16-deploy || true
echo "✅ Q16 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
