#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q05-cronjob-controls - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q5: CronJob guardrails..."

kubectl create namespace project-cron --dry-run=client -o yaml | kubectl apply -f -
kubectl delete cronjob snapshotter -n project-cron --ignore-not-found 2>/dev/null || true
kubectl delete job snapshotter-manual -n project-cron --ignore-not-found 2>/dev/null || true

touch /tmp/.mockc-q05-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q5 ==="

CJ="cronjob snapshotter -n project-cron"
check "schedule every 10 min" "$(jp $CJ -o jsonpath='{.spec.schedule}')" "*/10 * * * *"
check "successfulJobsHistoryLimit 2" "$(jp $CJ -o jsonpath='{.spec.successfulJobsHistoryLimit}')" "2"
check "failedJobsHistoryLimit 1" "$(jp $CJ -o jsonpath='{.spec.failedJobsHistoryLimit}')" "1"
check "concurrencyPolicy Forbid" "$(jp $CJ -o jsonpath='{.spec.concurrencyPolicy}')" "Forbid"
check "activeDeadlineSeconds 60" "$(jp $CJ -o jsonpath='{.spec.jobTemplate.spec.activeDeadlineSeconds}')" "60"
check "restartPolicy Never" "$(jp $CJ -o jsonpath='{.spec.jobTemplate.spec.template.spec.restartPolicy}')" "Never"
check "image busybox:1.36" "$(jp $CJ -o jsonpath='{.spec.jobTemplate.spec.template.spec.containers[0].image}')" "busybox:1.36"

check "manual job completed" "$(jp job snapshotter-manual -n project-cron -o jsonpath='{.status.succeeded}')" "1"
# created --from=cronjob: the job template carries the cronjob's container name
JC=$(jp job snapshotter-manual -n project-cron -o jsonpath='{.spec.template.spec.containers[0].name}')
check "manual job stems from the cronjob template" "$JC" "snapshotter"

check "cronjob suspended" "$(jp $CJ -o jsonpath='{.spec.suspend}')" "true"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q5..."
kubectl delete namespace project-cron --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockc-q05-setup || true
echo "✅ Q5 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
