#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# output-formatting/02-find-the-fact - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: clutter across three namespaces, three
# deterministic facts hidden in it.
set -euo pipefail

echo "🔧 Setting up output-formatting scenario 02..."

kubectl delete namespace east west north --ignore-not-found 2>/dev/null || true
for NS in east west north; do
  while kubectl get ns "$NS" >/dev/null 2>&1; do sleep 2; done
done
kubectl create namespace east
kubectl create namespace west
kubectl create namespace north
rm -f /root/old-image-ns.txt /root/node.txt /root/count.txt

# clutter deployments; the needle is payments in west (nginx:1.19.1)
kubectl create deployment frontend --image=nginx:1.27 -n east
kubectl create deployment payments --image=nginx:1.19.1 -n west
kubectl create deployment reports --image=nginx:1.27 -n north

# fact 2: target-pod in east
kubectl run target-pod -n east --image=busybox:1.36 --command -- sleep 3600

# fact 3: exactly 3 pods labeled team=ops, scattered
kubectl run ops-1 -n east --image=busybox:1.36 --labels=team=ops --command -- sleep 3600
kubectl run ops-2 -n east --image=busybox:1.36 --labels=team=ops --command -- sleep 3600
kubectl run ops-3 -n north --image=busybox:1.36 --labels=team=ops --command -- sleep 3600

# target-pod needs a nodeName assigned before the question makes sense
kubectl wait --for=condition=PodScheduled pod/target-pod -n east --timeout=60s

# prove the facts are in place
IMG_HITS=$(kubectl get deploy -A -o jsonpath='{range .items[*]}{.spec.template.spec.containers[0].image}{"\n"}{end}' | grep -c "nginx:1.19.1" || true)
OPS=$(kubectl get po -A -l team=ops --no-headers | wc -l | tr -d ' ')
if [ "$IMG_HITS" != "1" ] || [ "$OPS" != "3" ]; then
  echo "❌ ERROR: facts not planted right (1.19.1 deployments=$IMG_HITS, ops pods=$OPS)"
  exit 1
fi

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying output-formatting scenario 02 ==="

if [ -f /root/old-image-ns.txt ]; then
  check "old-image-ns.txt" "$(tr -d '[:space:]' < /root/old-image-ns.txt)" "west"
else bad "/root/old-image-ns.txt missing"; fi

if [ -f /root/node.txt ]; then
  WANT=$(kubectl get po target-pod -n east -o jsonpath='{.spec.nodeName}')
  check "node.txt matches target-pod's real node" "$(tr -d '[:space:]' < /root/node.txt)" "$WANT"
else bad "/root/node.txt missing"; fi

if [ -f /root/count.txt ]; then
  check "count.txt" "$(tr -d '[:space:]' < /root/count.txt)" "3"
else bad "/root/count.txt missing"; fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup
set -u
echo "🧹 Cleaning up output-formatting scenario 02..."
kubectl delete namespace east west north --ignore-not-found 2>/dev/null || true
rm -f /root/old-image-ns.txt /root/node.txt /root/count.txt
echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
