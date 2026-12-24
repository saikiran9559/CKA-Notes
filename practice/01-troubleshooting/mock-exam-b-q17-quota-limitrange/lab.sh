#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q17-quota-limitrange - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q17: quota admission trap..."

kubectl create namespace project-limited --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy worker -n project-limited --ignore-not-found 2>/dev/null || true
kubectl delete limitrange lr-defaults -n project-limited --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/17
rm -f /opt/course/17/reason.txt /opt/course/17/quota-after.txt

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ResourceQuota
metadata:
  name: limited-quota
  namespace: project-limited
spec:
  hard:
    requests.cpu: "1"
    requests.memory: 1Gi
    limits.cpu: "2"
    limits.memory: 2Gi
    pods: "5"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: worker
  namespace: project-limited
spec:
  replicas: 3
  selector:
    matchLabels: {app: worker}
  template:
    metadata:
      labels: {app: worker}
    spec:
      containers:
      - name: worker
        image: nginx:1-alpine
EOF

# record deployment spec hash to prove it stays untouched
kubectl get deploy worker -n project-limited -o jsonpath='{.metadata.generation}' \
  > /tmp/.mockb-q17-gen

# prove the fault: no pods may exist, and the RS must log FailedCreate
sleep 5
NPODS=$(kubectl get pods -n project-limited --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "$NPODS" != "0" ]; then
  echo "❌ ERROR: pods exist ($NPODS); the quota admission trap did not plant. Rerun setup."
  exit 1
fi
if ! kubectl describe rs -n project-limited 2>/dev/null | grep -q 'FailedCreate'; then
  echo "⚠️  FailedCreate event not visible yet; give the ReplicaSet a few seconds."
fi

touch /tmp/.mockb-q17-setup
echo ""
echo "✅ Environment ready (0 pods confirmed). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q17 ==="

if [ -s /opt/course/17/reason.txt ] \
   && grep -Eiq 'failed quota|must specify|exceeded quota' /opt/course/17/reason.txt; then
  ok "reason.txt names the quota admission rejection"
else
  bad "reason.txt missing or does not contain the FailedCreate message"
fi

LR="limitrange lr-defaults -n project-limited"
check "LR defaultRequest cpu" "$(jp $LR -o jsonpath='{.spec.limits[0].defaultRequest.cpu}')" "100m"
check "LR defaultRequest memory" "$(jp $LR -o jsonpath='{.spec.limits[0].defaultRequest.memory}')" "64Mi"
check "LR default (limit) cpu" "$(jp $LR -o jsonpath='{.spec.limits[0].default.cpu}')" "200m"
check "LR default (limit) memory" "$(jp $LR -o jsonpath='{.spec.limits[0].default.memory}')" "128Mi"

check "Deployment untouched (generation)" \
  "$(jp deploy worker -n project-limited -o jsonpath='{.metadata.generation}')" \
  "$(cat /tmp/.mockb-q17-gen 2>/dev/null)"

RUN=$(kubectl get pods -n project-limited -l app=worker --no-headers 2>/dev/null | grep -c Running)
check "3 worker pods Running" "$RUN" "3"

# pods must carry the injected defaults (that is the mechanism)
REQ=$(kubectl get pods -n project-limited -l app=worker \
  -o jsonpath='{.items[0].spec.containers[0].resources.requests.cpu}' 2>/dev/null)
check "pods got the default cpu request injected" "$REQ" "100m"

if [ -s /opt/course/17/quota-after.txt ] && grep -q 'requests.cpu' /opt/course/17/quota-after.txt; then
  ok "quota-after.txt holds the quota usage"
else
  bad "quota-after.txt missing or not describe-quota output"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q17..."
kubectl delete namespace project-limited --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/17 || true
rm -f /tmp/.mockb-q17-setup /tmp/.mockb-q17-gen || true
echo "✅ Q17 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
