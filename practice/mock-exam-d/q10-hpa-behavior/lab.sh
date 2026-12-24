#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q10-hpa-behavior - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

MS_URL="https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q10: HPA behavior (installing metrics pipeline)..."

# metrics-server is infrastructure here, not the task
if ! kubectl top node >/dev/null 2>&1; then
  kubectl apply -f "$MS_URL"
  kubectl -n kube-system patch deploy metrics-server --type json -p '[
    {"op": "add", "path": "/spec/template/spec/containers/0/args/-",
     "value": "--kubelet-insecure-tls"}
  ]' 2>/dev/null || true
  kubectl -n kube-system rollout status deploy/metrics-server --timeout=180s
  for i in $(seq 1 40); do
    kubectl top node >/dev/null 2>&1 && break
    sleep 5
  done
fi
kubectl top node >/dev/null 2>&1 || { echo "❌ ERROR: metrics pipeline not up; rerun setup."; exit 1; }

kubectl create namespace project-scale --dry-run=client -o yaml | kubectl apply -f -
kubectl delete hpa api -n project-scale --ignore-not-found 2>/dev/null || true
kubectl delete deploy api -n project-scale --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/10
rm -f /opt/course/10/hpa.txt

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: project-scale
spec:
  replicas: 2
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
      - name: api
        image: nginx:1-alpine
        resources:
          requests:
            cpu: 100m
            memory: 50Mi
EOF
kubectl rollout status -n project-scale deploy/api --timeout=120s

touch /tmp/.mockd-q10-setup
echo ""
echo "✅ Environment ready (metrics pipeline running). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q10 ==="

H="hpa api -n project-scale"
check "targets Deployment api" "$(jp $H -o jsonpath='{.spec.scaleTargetRef.kind}/{.spec.scaleTargetRef.name}')" "Deployment/api"
check "minReplicas 2" "$(jp $H -o jsonpath='{.spec.minReplicas}')" "2"
check "maxReplicas 6" "$(jp $H -o jsonpath='{.spec.maxReplicas}')" "6"
check "cpu 60% utilization" "$(jp $H -o jsonpath='{.spec.metrics[0].resource.name}/{.spec.metrics[0].resource.target.averageUtilization}')" "cpu/60"

check "scaleDown stabilization 120" "$(jp $H -o jsonpath='{.spec.behavior.scaleDown.stabilizationWindowSeconds}')" "120"
check "scaleDown policy 1 Pod / 60s" "$(jp $H -o jsonpath='{.spec.behavior.scaleDown.policies[0].type}/{.spec.behavior.scaleDown.policies[0].value}/{.spec.behavior.scaleDown.policies[0].periodSeconds}')" "Pods/1/60"
check "scaleUp policy 2 Pods / 60s" "$(jp $H -o jsonpath='{.spec.behavior.scaleUp.policies[0].type}/{.spec.behavior.scaleUp.policies[0].value}/{.spec.behavior.scaleUp.policies[0].periodSeconds}')" "Pods/2/60"

CUR=$(jp $H -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}')
[ -n "$CUR" ] && ok "HPA reports a live CPU metric (${CUR}%)" \
              || bad "HPA metric still <unknown>; metrics not flowing"

if [ -s /opt/course/10/hpa.txt ] && grep -q 'api' /opt/course/10/hpa.txt \
   && grep -q '%' /opt/course/10/hpa.txt && ! grep -q '<unknown>' /opt/course/10/hpa.txt; then
  ok "hpa.txt captured a live reading"
else
  bad "hpa.txt missing, or captured <unknown>"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q10..."
kubectl delete namespace project-scale --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/10 || true
rm -f /tmp/.mockd-q10-setup || true
echo "ℹ️  metrics-server left installed (other questions may use it)."
echo "✅ Q10 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
