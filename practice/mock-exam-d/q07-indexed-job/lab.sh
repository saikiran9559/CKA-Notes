#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q07-indexed-job - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q7: indexed Job..."

kubectl create namespace project-batch --dry-run=client -o yaml | kubectl apply -f -
kubectl delete job chunk-processor -n project-batch --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/7
rm -f /opt/course/7/chunk4.txt

touch /tmp/.mockd-q07-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q7 ==="

J="job chunk-processor -n project-batch"
check "completions 6" "$(jp $J -o jsonpath='{.spec.completions}')" "6"
check "parallelism 2" "$(jp $J -o jsonpath='{.spec.parallelism}')" "2"
check "completionMode Indexed" "$(jp $J -o jsonpath='{.spec.completionMode}')" "Indexed"
check "backoffLimit 3" "$(jp $J -o jsonpath='{.spec.backoffLimit}')" "3"
check "ttlSecondsAfterFinished 3600" "$(jp $J -o jsonpath='{.spec.ttlSecondsAfterFinished}')" "3600"
check "image busybox:1.36" "$(jp $J -o jsonpath='{.spec.template.spec.containers[0].image}')" "busybox:1.36"
check "6 succeeded" "$(jp $J -o jsonpath='{.status.succeeded}')" "6"

GOT=$(cat /opt/course/7/chunk4.txt 2>/dev/null | grep -o 'processing chunk 4')
check "chunk4.txt holds the chunk 4 log line" "$GOT" "processing chunk 4"

# cross-check against the real chunk-4 pod if it still exists
P4=$(kubectl get pods -n project-batch \
  -l batch.kubernetes.io/job-completion-index=4 \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if [ -n "$P4" ]; then
  kubectl -n project-batch logs "$P4" 2>/dev/null | grep -q 'processing chunk 4' \
    && ok "pod with completion-index 4 logged its chunk" \
    || bad "the index-4 pod's logs do not show chunk 4"
else
  ok "index-4 pod already TTL-cleaned; file check stands"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q7..."
kubectl delete namespace project-batch --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/7 || true
rm -f /tmp/.mockd-q07-setup || true
echo "✅ Q7 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
