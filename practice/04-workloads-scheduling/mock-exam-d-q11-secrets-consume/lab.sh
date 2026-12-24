#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q11-secrets-consume - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q11: secrets..."

kubectl create namespace project-secure --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod vault-client -n project-secure --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete secret db-creds api-key -n project-secure --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/11
rm -f /opt/course/11/password.txt

kubectl -n project-secure create secret generic db-creds \
  --from-literal=user=admin --from-literal=password='sup3rDB!pass'

touch /tmp/.mockd-q11-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q11 ==="

GOT=$(cat /opt/course/11/password.txt 2>/dev/null | tr -d '\n')
check "password.txt decoded correctly" "$GOT" "sup3rDB!pass"

K=$(jp secret api-key -n project-secure -o jsonpath='{.data.key}' | base64 -d 2>/dev/null)
check "secret api-key literal" "$K" "K8S-D-11-KEY"

P="pod vault-client -n project-secure"
check "pod Running" "$(jp $P -o jsonpath='{.status.phase}')" "Running"

RO=$(jp $P -o jsonpath='{.spec.containers[0].volumeMounts[?(@.mountPath=="/etc/creds")].readOnly}')
check "db-creds mounted read-only at /etc/creds" "$RO" "true"
SN=$(jp $P -o jsonpath='{.spec.volumes[?(@.secret.secretName=="db-creds")].secret.secretName}')
check "volume sourced from secret db-creds" "$SN" "db-creds"

REF=$(jp $P -o jsonpath='{.spec.containers[0].env[?(@.name=="API_KEY")].valueFrom.secretKeyRef.name}')
check "API_KEY via secretKeyRef api-key" "$REF" "api-key"

LIVE=$(kubectl -n project-secure exec vault-client -- cat /etc/creds/password 2>/dev/null)
check "password readable in the pod" "$LIVE" "sup3rDB!pass"
LIVEENV=$(kubectl -n project-secure exec vault-client -- sh -c 'echo $API_KEY' 2>/dev/null)
check "API_KEY visible in the pod" "$LIVEENV" "K8S-D-11-KEY"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q11..."
kubectl delete namespace project-secure --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/11 || true
rm -f /tmp/.mockd-q11-setup || true
echo "✅ Q11 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
