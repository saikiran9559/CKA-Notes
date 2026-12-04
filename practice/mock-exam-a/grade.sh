#!/usr/bin/env bash
# Mock Exam A grader: runs `lab.sh verify` for every question whose
# setup marker exists and totals the weighted score. Questions never
# set up are skipped (not counted as attempted).
set -u

DIR=$(cd "$(dirname "$0")" && pwd)

# qNN weight folder
TABLE="
01 4 q01-kubeconfig-extract
02 4 q02-qos-eviction-order
03 6 q03-gateway-api-migration
04 5 q04-pv-pvc-deployment
05 6 q05-storageclass-job-backup
06 7 q06-rbac-api-from-pod
07 5 q07-daemonset-all-nodes
08 6 q08-one-pod-per-node
09 7 q09-networkpolicy-egress
10 5 q10-static-pod-service
11 6 q11-manual-scheduling
12 8 q12-fix-kubelet
13 8 q13-etcd-backup-restore
14 4 q14-cert-expiration
15 6 q15-coredns-custom-domain
16 5 q16-multi-container-pod
17 8 q17-kustomize-hpa
"

SCORE=0; MAX=0; SKIPPED=0
printf "%-4s %-34s %-9s %s\n" "Q" "Topic" "Weight" "Result"
printf '%.0s-' $(seq 1 62); echo ""

while read -r N W F; do
  [ -z "${N:-}" ] && continue
  if [ ! -f "/tmp/.mock-q${N}-setup" ]; then
    printf "%-4s %-34s %-9s %s\n" "$N" "$F" "${W}%" "skipped (no setup)"
    SKIPPED=$((SKIPPED+1))
    continue
  fi
  MAX=$((MAX+W))
  if bash "$DIR/$F/lab.sh" verify >/dev/null 2>&1; then
    printf "%-4s %-34s %-9s %s\n" "$N" "$F" "${W}%" "PASS"
    SCORE=$((SCORE+W))
  else
    printf "%-4s %-34s %-9s %s\n" "$N" "$F" "${W}%" "FAIL (run lab.sh verify for details)"
  fi
done <<EOF
$TABLE
EOF

echo ""
echo "Attempted weight: ${MAX}% | Scored: ${SCORE}% | Skipped questions: ${SKIPPED}"
if [ "$MAX" -gt 0 ]; then
  PCT=$(( SCORE * 100 / MAX ))
  echo "Score on attempted: ${PCT}% (exam pass mark: 66% of the FULL 100)"
fi
echo "Full-exam score so far: ${SCORE}/100"
