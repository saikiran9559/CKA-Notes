#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-3/02-failedmount-secret - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

NS=payments-api

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 3-2: the silent ContainerCreating..."

kubectl delete namespace $NS --ignore-not-found --wait=true 2>/dev/null || true
rm -f /root/r3-2-missing.txt

kubectl create namespace $NS
# the REAL secret (correct, per the security team)
kubectl create secret generic api-keys -n $NS \
  --from-literal=token=s3cr3t --from-literal=url=https://pay.example
# the deployment references a TYPO'd name
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: payments-api
spec:
  replicas: 1
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
      - name: api
        image: nginx:1.27-alpine
        volumeMounts:
        - name: creds
          mountPath: /etc/creds
          readOnly: true
      volumes:
      - name: creds
        secret:
          secretName: api-key        # <- the typo: real one is api-keys
EOF

# prove the fault: pod stuck ContainerCreating with a FailedMount event
STUCK=""
for _ in $(seq 1 30); do
  PHASE=$(kubectl get pods -n $NS -l app=api -o jsonpath='{.items[0].status.phase}' 2>/dev/null || true)
  EVENT=$(kubectl get events -n $NS --field-selector reason=FailedMount -o name 2>/dev/null | head -1)
  [ "$PHASE" = "Pending" ] && [ -n "$EVENT" ] && { STUCK=yes; break; }
  sleep 3
done
[ "$STUCK" = "yes" ] || { echo "❌ ERROR: FailedMount symptom did not appear; setup failed."; exit 1; }

touch /tmp/.r3-2-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Drill 3-2 ==="

MISSING=$(tr -d '[:space:]"' < /root/r3-2-missing.txt 2>/dev/null)
check "missing object identified" "$MISSING" "api-key"

READY=""
for _ in $(seq 1 20); do
  READY=$(kubectl get deploy api -n $NS -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
  [ "$READY" = "1" ] && break
  sleep 3
done
check "deployment api 1/1 ready" "$READY" "1"

REF=$(kubectl get deploy api -n $NS -o jsonpath='{.spec.template.spec.volumes[0].secret.secretName}' 2>/dev/null)
check "volume now references the real secret api-keys" "$REF" "api-keys"

kubectl get secret api-key -n $NS >/dev/null 2>&1 \
  && bad "a secret named api-key was created; the DEPLOYMENT had the typo" \
  || ok "no duplicate secret created"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 3-2..."
kubectl delete namespace $NS --ignore-not-found 2>/dev/null || true
rm -f /root/r3-2-missing.txt /tmp/.r3-2-setup || true
echo "✅ Drill 3-2 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
