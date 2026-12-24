#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# storage/03-default-storageclass - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 03 setup: ensures the baseline default SC is local-path,
# cleans previous attempts. Creating the new class is the exercise.
set -euo pipefail

echo "🔧 Setting up scenario 03: default StorageClass switch..."

if ! kubectl get sc local-path >/dev/null 2>&1; then
  echo "❌ ERROR: StorageClass local-path not found. This drill expects the"
  echo "   KillerCoda kubeadm playground (local-path provisioner installed)."
  exit 1
fi

kubectl create namespace scdemo --dry-run=client -o yaml | kubectl apply -f -

# clean reruns and restore the baseline default
kubectl delete pod quiet-pod -n scdemo --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc quiet-claim -n scdemo --ignore-not-found 2>/dev/null || true
kubectl delete sc slow-storage --ignore-not-found 2>/dev/null || true
kubectl patch sc local-path -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}' >/dev/null

echo ""
echo "📋 Baseline:"
kubectl get sc
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 03 ==="

check "SC slow-storage provisioner"      "$(jp sc slow-storage -o jsonpath='{.provisioner}')" "rancher.io/local-path"
check "SC slow-storage WaitForFirstConsumer" "$(jp sc slow-storage -o jsonpath='{.volumeBindingMode}')" "WaitForFirstConsumer"
check "SC slow-storage reclaim Delete"   "$(jp sc slow-storage -o jsonpath='{.reclaimPolicy}')" "Delete"

check "slow-storage IS the default"      "$(jp sc slow-storage -o jsonpath='{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}')" "true"
LP_DEF=$(jp sc local-path -o jsonpath='{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}')
if [ "$LP_DEF" = "true" ]; then
  bad "local-path is STILL a default (two defaults = broken)"
else
  ok "local-path is no longer a default"
fi

check "quiet-claim got class slow-storage" "$(jp pvc quiet-claim -n scdemo -o jsonpath='{.spec.storageClassName}')" "slow-storage"
check "quiet-claim is Bound"             "$(jp pvc quiet-claim -n scdemo -o jsonpath='{.status.phase}')" "Bound"
check "quiet-claim requests 100Mi"       "$(jp pvc quiet-claim -n scdemo -o jsonpath='{.spec.resources.requests.storage}')" "100Mi"

check "quiet-pod Running"                "$(jp pod quiet-pod -n scdemo -o jsonpath='{.status.phase}')" "Running"
check "quiet-pod mounts quiet-claim"     "$(jp pod quiet-pod -n scdemo -o jsonpath='{.spec.volumes[?(@.persistentVolumeClaim.claimName=="quiet-claim")].persistentVolumeClaim.claimName}')" "quiet-claim"
check "mountPath /data"                  "$(jp pod quiet-pod -n scdemo -o jsonpath='{.spec.containers[0].volumeMounts[?(@.mountPath=="/data")].mountPath}')" "/data"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup: removes created objects and RESTORES local-path
# as the default StorageClass (the scenario's whole point was flipping it).
set -u

echo "🧹 Cleaning up scenario 03..."

kubectl delete pod quiet-pod -n scdemo --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc quiet-claim -n scdemo --ignore-not-found 2>/dev/null || true
# the dynamically provisioned PV follows its claim (reclaimPolicy Delete)
kubectl delete namespace scdemo --ignore-not-found 2>/dev/null || true
kubectl delete sc slow-storage --ignore-not-found 2>/dev/null || true

if kubectl get sc local-path >/dev/null 2>&1; then
  kubectl patch sc local-path \
    -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}' >/dev/null
  echo "   local-path restored as the default StorageClass"
fi

echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
