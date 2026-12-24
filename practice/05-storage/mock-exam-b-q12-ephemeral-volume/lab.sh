#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q12-ephemeral-volume - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

LPP_URL="https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.30/deploy/local-path-storage.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q12: generic ephemeral volume..."

kubectl apply -f "$LPP_URL"
kubectl rollout status -n local-path-storage deploy/local-path-provisioner --timeout=120s

kubectl create namespace project-vault --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod renderer -n project-vault --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc renderer-cache-vol -n project-vault --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/12
rm -f /opt/course/12/pvc-name.txt

kubectl get sc local-path >/dev/null

touch /tmp/.mockb-q12-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q12 ==="

check "pod renderer Running" "$(jp pod renderer -n project-vault -o jsonpath='{.status.phase}')" "Running"

# must be a generic ephemeral volume, not emptyDir / plain claim
TPL=$(jp pod renderer -n project-vault -o jsonpath='{.spec.volumes[?(@.name=="cache-vol")].ephemeral.volumeClaimTemplate.spec.storageClassName}')
check "cache-vol is ephemeral with class local-path" "$TPL" "local-path"
PVCREF=$(jp pod renderer -n project-vault -o jsonpath='{.spec.volumes[?(@.name=="cache-vol")].persistentVolumeClaim.claimName}')
[ -z "$PVCREF" ] && ok "no plain persistentVolumeClaim reference used" \
                 || bad "volume uses a plain PVC reference; task wants an ephemeral template"

M=$(jp pod renderer -n project-vault -o jsonpath='{.spec.containers[0].volumeMounts[?(@.name=="cache-vol")].mountPath}')
check "mounted at /scratch" "$M" "/scratch"

check "auto PVC renderer-cache-vol Bound" "$(jp pvc renderer-cache-vol -n project-vault -o jsonpath='{.status.phase}')" "Bound"
check "PVC requests 200Mi" "$(jp pvc renderer-cache-vol -n project-vault -o jsonpath='{.spec.resources.requests.storage}')" "200Mi"
OWNER=$(jp pvc renderer-cache-vol -n project-vault -o jsonpath='{.metadata.ownerReferences[0].kind}/{.metadata.ownerReferences[0].name}')
check "PVC owned by the Pod" "$OWNER" "Pod/renderer"

GOT=$(tr -d '[:space:]' < /opt/course/12/pvc-name.txt 2>/dev/null)
check "pvc-name.txt" "$GOT" "renderer-cache-vol"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q12..."
kubectl delete namespace project-vault --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/12 || true
rm -f /tmp/.mockb-q12-setup || true
echo "✅ Q12 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
