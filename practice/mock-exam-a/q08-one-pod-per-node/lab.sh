#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q08-one-pod-per-node - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q8: one Pod per node..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

kubectl create namespace project-tiger --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy deploy-important -n project-tiger --ignore-not-found 2>/dev/null || true

touch /tmp/.mock-q08-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q8 ==="

check "replicas 3" "$(jp deploy deploy-important -n project-tiger -o jsonpath='{.spec.replicas}')" "3"
check "Deployment label id=very-important" "$(jp deploy deploy-important -n project-tiger -o jsonpath='{.metadata.labels.id}')" "very-important"
check "Pod template label id=very-important" "$(jp deploy deploy-important -n project-tiger -o jsonpath='{.spec.template.metadata.labels.id}')" "very-important"

C=$(jp deploy deploy-important -n project-tiger -o jsonpath='{range .spec.template.spec.containers[*]}{.name}={.image} {end}')
case "$C" in
  *"container1=nginx:1-alpine"*) ok "container1 nginx:1-alpine" ;;
  *) bad "container1 nginx:1-alpine (got: '$C')" ;;
esac
case "$C" in
  *"container2=registry.k8s.io/pause:3.10"*) ok "container2 pause:3.10" ;;
  *) bad "container2 registry.k8s.io/pause:3.10 (got: '$C')" ;;
esac

# the mechanism must be in the spec (no nodeName shortcuts)
SPEC=$(jp deploy deploy-important -n project-tiger -o json)
if echo "$SPEC" | grep -q 'podAntiAffinity\|topologySpreadConstraints'; then
  ok "spread mechanism present (anti-affinity or topology spread)"
else
  bad "no podAntiAffinity / topologySpreadConstraints in the spec"
fi
echo "$SPEC" | grep -q '"nodeName"' \
  && bad "nodeName found in the Pod template; that bypasses the lesson" \
  || ok "no nodeName shortcut used"
echo "$SPEC" | grep -q 'kubernetes.io/hostname' \
  && ok "topologyKey kubernetes.io/hostname used" \
  || bad "topologyKey kubernetes.io/hostname not found"

RUNNING=$(kubectl get pods -n project-tiger -l id=very-important --no-headers 2>/dev/null | grep -c Running)
PENDING=$(kubectl get pods -n project-tiger -l id=very-important --no-headers 2>/dev/null | grep -c Pending)
check "exactly 2 Pods Running" "$RUNNING" "2"
check "exactly 1 Pod Pending" "$PENDING" "1"

DISTINCT=$(kubectl get pods -n project-tiger -l id=very-important \
  -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.spec.nodeName}{"\n"}{end}' 2>/dev/null | sort -u | sed '/^$/d' | wc -l | tr -d ' ')
check "running Pods on 2 distinct nodes" "$DISTINCT" "2"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q8..."
kubectl delete deploy deploy-important -n project-tiger --ignore-not-found 2>/dev/null || true
if ! kubectl get ds ds-important -n project-tiger >/dev/null 2>&1; then
  kubectl delete namespace project-tiger --ignore-not-found 2>/dev/null || true
fi
rm -f /tmp/.mock-q08-setup || true
echo "✅ Q8 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
