#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# storage/04-shared-volume-sidecar - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 04 setup: namespace only; the pod is the exercise.
set -euo pipefail

echo "🔧 Setting up scenario 04: shared emptyDir..."

kubectl create namespace sharens --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pod content-pod -n sharens --ignore-not-found --force --grace-period=0 2>/dev/null || true

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 04 ==="

check "pod Running"      "$(jp pod content-pod -n sharens -o jsonpath='{.status.phase}')" "Running"

READY=$(jp pod content-pod -n sharens -o jsonpath='{range .status.containerStatuses[*]}{.ready}{end}')
check "both containers ready (2/2)" "$READY" "truetrue"

# volume shared is emptyDir (jsonpath returns {} / map for an empty emptyDir)
HAS_ED=$(jp pod content-pod -n sharens -o jsonpath='{.spec.volumes[?(@.name=="shared")].emptyDir}')
if [ -n "$HAS_ED" ]; then ok "volume 'shared' is emptyDir"; else bad "volume 'shared' missing or not emptyDir"; fi

for c in writer reader; do
  MP=$(jp pod content-pod -n sharens -o jsonpath="{.spec.containers[?(@.name=='$c')].volumeMounts[?(@.name=='shared')].mountPath}")
  check "container $c mounts shared at /data" "$MP" "/data"
done

# the actual point: reader sees writer's lines
if kubectl logs content-pod -n sharens -c reader --tail=5 2>/dev/null | grep -q "generated"; then
  ok "reader streams the writer's lines (share proven)"
else
  bad "reader logs show no 'generated' lines; volume not shared or commands wrong"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 04..."

kubectl delete pod content-pod -n sharens --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete namespace sharens --ignore-not-found 2>/dev/null || true

echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
