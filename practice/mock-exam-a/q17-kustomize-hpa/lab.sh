#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q17-kustomize-hpa - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

BASE=/opt/course/17/api-gateway

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q17: Kustomize + HPA..."

rm -rf "$BASE"
mkdir -p "$BASE/base" "$BASE/staging" "$BASE/prod"

cat > "$BASE/base/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- configmap.yaml
EOF

cat > "$BASE/base/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-gateway
  labels: {app: api-gateway}
spec:
  replicas: 2
  selector:
    matchLabels: {app: api-gateway}
  template:
    metadata:
      labels: {app: api-gateway}
    spec:
      containers:
      - name: api-gateway
        image: nginx:1-alpine
        resources:
          requests:
            cpu: 100m
            memory: 50Mi
EOF

cat > "$BASE/base/configmap.yaml" <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: horizontal-scaling-config
data:
  horizontal-scaling: "70"
EOF

cat > "$BASE/staging/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: api-gateway-staging
resources:
- ../base
EOF

cat > "$BASE/prod/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: api-gateway-prod
resources:
- ../base
EOF

kubectl create namespace api-gateway-staging --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace api-gateway-prod --dry-run=client -o yaml | kubectl apply -f -

# clean rerun leftovers, then deploy the starting state
kubectl delete hpa api-gateway -n api-gateway-staging --ignore-not-found 2>/dev/null || true
kubectl delete hpa api-gateway -n api-gateway-prod --ignore-not-found 2>/dev/null || true
kubectl apply -k "$BASE/staging"
kubectl apply -k "$BASE/prod"
kubectl rollout status -n api-gateway-staging deploy/api-gateway --timeout=120s
kubectl rollout status -n api-gateway-prod deploy/api-gateway --timeout=120s

# prove the starting state: the legacy ConfigMap is live in both
for NS in api-gateway-staging api-gateway-prod; do
  kubectl get cm horizontal-scaling-config -n "$NS" >/dev/null
done

touch /tmp/.mock-q17-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q17 ==="

# config level: builds must not emit the ConfigMap anymore
for OV in staging prod; do
  if kubectl kustomize "$BASE/$OV" 2>/dev/null | grep -q horizontal-scaling-config; then
    bad "kustomize build of $OV still emits horizontal-scaling-config"
  else
    ok "kustomize build of $OV is free of the ConfigMap"
  fi
done

# cluster level
for NS in api-gateway-staging api-gateway-prod; do
  if kubectl get cm horizontal-scaling-config -n "$NS" >/dev/null 2>&1; then
    bad "ConfigMap still exists in $NS (apply -k does not prune; delete it)"
  else
    ok "ConfigMap gone from $NS"
  fi
done

for NS in api-gateway-staging api-gateway-prod; do
  check "HPA targets Deployment api-gateway ($NS)" \
    "$(jp hpa api-gateway -n $NS -o jsonpath='{.spec.scaleTargetRef.kind}/{.spec.scaleTargetRef.name}')" "Deployment/api-gateway"
  check "HPA minReplicas 2 ($NS)" "$(jp hpa api-gateway -n $NS -o jsonpath='{.spec.minReplicas}')" "2"
  CPU=$(jp hpa api-gateway -n $NS -o jsonpath='{.spec.metrics[0].resource.name}/{.spec.metrics[0].resource.target.averageUtilization}')
  check "HPA 50% average cpu ($NS)" "$CPU" "cpu/50"
done
check "HPA maxReplicas 4 (staging)" "$(jp hpa api-gateway -n api-gateway-staging -o jsonpath='{.spec.maxReplicas}')" "4"
check "HPA maxReplicas 6 (prod)"    "$(jp hpa api-gateway -n api-gateway-prod -o jsonpath='{.spec.maxReplicas}')" "6"

for NS in api-gateway-staging api-gateway-prod; do
  R=$(jp deploy api-gateway -n $NS -o jsonpath='{.status.readyReplicas}')
  [ "${R:-0}" -ge 1 ] && ok "deployment still running in $NS" \
                      || bad "deployment not running in $NS"
done

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q17..."
kubectl delete namespace api-gateway-staging --ignore-not-found 2>/dev/null || true
kubectl delete namespace api-gateway-prod --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/17 || true
rm -f /tmp/.mock-q17-setup || true
echo "✅ Q17 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
