#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q11-rollout-undo-strategy - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

GOOD="nginx:1-alpine"
BAD="nginx:1-alpine-broken-build-7f3a"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q11: stuck rollout..."

kubectl create namespace project-release --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy orders -n project-release --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/11
rm -f /opt/course/11/bad-image.txt

kubectl create deployment orders -n project-release \
  --image="$GOOD" --replicas=3 --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout status -n project-release deploy/orders --timeout=120s

# ship the broken image (tag that cannot exist)
kubectl -n project-release set image deploy/orders "nginx=$BAD"

# prove the fault: a pod must reach ImagePullBackOff/ErrImagePull
BROKEN=""
for i in $(seq 1 30); do
  if kubectl get pods -n project-release --no-headers 2>/dev/null \
      | grep -Eq 'ImagePullBackOff|ErrImagePull'; then BROKEN=yes; break; fi
  sleep 2
done
if [ -z "$BROKEN" ]; then
  echo "❌ ERROR: no pod entered ImagePullBackOff; fault did not plant. Rerun setup."
  exit 1
fi

touch /tmp/.mockb-q11-setup
echo ""
kubectl get pods -n project-release
echo ""
echo "✅ Environment ready (rollout confirmed stuck). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q11 ==="

GOTBAD=$(tr -d '[:space:]' < /opt/course/11/bad-image.txt 2>/dev/null)
check "bad-image.txt" "$GOTBAD" "$BAD"

check "image rolled back" "$(jp deploy orders -n project-release -o jsonpath='{.spec.template.spec.containers[0].image}')" "$GOOD"
check "3 ready replicas" "$(jp deploy orders -n project-release -o jsonpath='{.status.readyReplicas}')" "3"

check "maxSurge 1" "$(jp deploy orders -n project-release -o jsonpath='{.spec.strategy.rollingUpdate.maxSurge}')" "1"
check "maxUnavailable 0" "$(jp deploy orders -n project-release -o jsonpath='{.spec.strategy.rollingUpdate.maxUnavailable}')" "0"

STUCK=$(kubectl get pods -n project-release --no-headers 2>/dev/null | grep -Ec 'ImagePullBackOff|ErrImagePull')
check "no broken pods left" "$STUCK" "0"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q11..."
kubectl delete namespace project-release --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/11 || true
rm -f /tmp/.mockb-q11-setup || true
echo "✅ Q11 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
