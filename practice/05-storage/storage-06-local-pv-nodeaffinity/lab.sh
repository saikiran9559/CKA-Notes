#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# storage/06-local-pv-nodeaffinity - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 06 setup: picks the target node, prepares its disk dir.
# Building SC + local PV + PVC + pod is the exercise.
set -euo pipefail

echo "🔧 Setting up scenario 06: local PV with nodeAffinity..."

TARGET=$(kubectl get nodes --no-headers | grep -v "control-plane\|master" | awk '{print $1}' | head -1)
[ -z "$TARGET" ] && TARGET=$(hostname)
echo "$TARGET" > /tmp/.local-pv-target

if [ "$TARGET" = "$(hostname)" ]; then
  sudo mkdir -p /mnt/local-disk
  sudo rm -f /mnt/local-disk/proof.txt
else
  ssh -o StrictHostKeyChecking=no "$TARGET" \
    'mkdir -p /mnt/local-disk && rm -f /mnt/local-disk/proof.txt'
fi

kubectl create namespace localns --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete pod local-pod -n localns --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc local-claim -n localns --ignore-not-found 2>/dev/null || true
kubectl delete pv local-pv --ignore-not-found 2>/dev/null || true
kubectl delete sc local-disks --ignore-not-found 2>/dev/null || true

echo ""
echo "✅ Environment ready. Target node: $TARGET. Start your timer!"
}

do_verify() {
# Scenario 06 verifier (node-aware by design)
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 06 ==="

TARGET=$(cat /tmp/.local-pv-target 2>/dev/null || true)
if [ -z "$TARGET" ]; then
  bad "setup marker /tmp/.local-pv-target missing; rerun "bash lab.sh setup""; echo "=== $PASS passed, $FAIL failed ==="; exit 1
fi
echo "target node: $TARGET"

check "SC local-disks provisioner"     "$(jp sc local-disks -o jsonpath='{.provisioner}')" "kubernetes.io/no-provisioner"
check "SC WaitForFirstConsumer"        "$(jp sc local-disks -o jsonpath='{.volumeBindingMode}')" "WaitForFirstConsumer"

check "PV local-pv uses type local"    "$(jp pv local-pv -o jsonpath='{.spec.local.path}')" "/mnt/local-disk"
check "PV class local-disks"           "$(jp pv local-pv -o jsonpath='{.spec.storageClassName}')" "local-disks"
AFF=$(jp pv local-pv -o jsonpath='{.spec.nodeAffinity.required.nodeSelectorTerms[0].matchExpressions[0].values[0]}')
check "PV nodeAffinity pins $TARGET"   "$AFF" "$TARGET"

check "PVC local-claim Bound"          "$(jp pvc local-claim -n localns -o jsonpath='{.status.phase}')" "Bound"
check "PVC bound to local-pv"          "$(jp pvc local-claim -n localns -o jsonpath='{.spec.volumeName}')" "local-pv"

check "pod local-pod Running"          "$(jp pod local-pod -n localns -o jsonpath='{.status.phase}')" "Running"
check "pod landed on $TARGET (steered by the PV, not a nodeSelector)" \
      "$(jp pod local-pod -n localns -o jsonpath='{.spec.nodeName}')" "$TARGET"
SEL=$(jp pod local-pod -n localns -o jsonpath='{.spec.nodeSelector}')
if [ -z "$SEL" ]; then
  ok "pod has no nodeSelector (scheduling came from the PV's affinity)"
else
  bad "pod carries a nodeSelector ($SEL); the point was letting the PV steer it"
fi

# node-aware disk check: look where the pod runs
if [ "$TARGET" = "$(hostname)" ]; then
  FOUND=$(sudo test -f /mnt/local-disk/proof.txt && echo yes || echo no)
else
  FOUND=$(ssh -o StrictHostKeyChecking=no "$TARGET" \
    'test -f /mnt/local-disk/proof.txt && echo yes || echo no' 2>/dev/null)
fi
if [ "${FOUND:-no}" = "yes" ]; then
  ok "proof.txt is on $TARGET's disk"
else
  bad "no /mnt/local-disk/proof.txt on $TARGET (task 5 exec missing?)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 06 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 06..."

TARGET=$(cat /tmp/.local-pv-target 2>/dev/null || true)

kubectl delete pod local-pod -n localns --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc local-claim -n localns --ignore-not-found 2>/dev/null || true
kubectl delete pv local-pv --ignore-not-found 2>/dev/null || true
kubectl delete sc local-disks --ignore-not-found 2>/dev/null || true
kubectl delete namespace localns --ignore-not-found 2>/dev/null || true
rm -f /tmp/.local-pv-target

if [ -n "$TARGET" ]; then
  if [ "$TARGET" = "$(hostname)" ]; then
    sudo rm -rf /mnt/local-disk
  else
    ssh -o StrictHostKeyChecking=no "$TARGET" 'rm -rf /mnt/local-disk' 2>/dev/null || true
  fi
fi

echo "✅ Scenario 06 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
