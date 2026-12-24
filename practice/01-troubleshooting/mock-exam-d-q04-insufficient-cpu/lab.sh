#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q04-insufficient-cpu - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q4: unsatisfiable requests..."

kubectl create namespace project-size --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy cruncher -n project-size --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/4
rm -f /opt/course/4/reason.txt

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cruncher
  namespace: project-size
spec:
  replicas: 1
  selector:
    matchLabels: {app: cruncher}
  template:
    metadata:
      labels: {app: cruncher}
    spec:
      containers:
      - name: cruncher
        image: nginx:1-alpine
        resources:
          requests:
            cpu: "64"
            memory: 128Mi
EOF

# prove the fault: FailedScheduling / Insufficient cpu
STUCK=""
for i in $(seq 1 20); do
  if kubectl get events -n project-size 2>/dev/null | grep -q 'Insufficient cpu'; then STUCK=yes; break; fi
  sleep 3
done
if [ -z "$STUCK" ]; then
  echo "❌ ERROR: no Insufficient cpu event appeared; does a node really have 64 CPUs? Rerun setup."
  exit 1
fi

touch /tmp/.mockd-q04-setup
echo ""
kubectl get pods -n project-size
echo ""
echo "✅ Environment ready (pod confirmed Pending). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q4 ==="

grep -q 'Insufficient cpu' /opt/course/4/reason.txt 2>/dev/null \
  && ok "reason.txt names Insufficient cpu" \
  || bad "reason.txt missing or lacks the Insufficient cpu event text"

D="deploy cruncher -n project-size"
check "request cpu 100m"   "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')" "100m"
check "request mem 128Mi"  "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory}')" "128Mi"
check "limit cpu 500m"     "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.limits.cpu}')" "500m"
check "limit mem 256Mi"    "$(jp $D -o jsonpath='{.spec.template.spec.containers[0].resources.limits.memory}')" "256Mi"
check "1/1 ready"          "$(jp $D -o jsonpath='{.status.readyReplicas}')" "1"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q4..."
kubectl delete namespace project-size --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/4 || true
rm -f /tmp/.mockd-q04-setup || true
echo "✅ Q4 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
