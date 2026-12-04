#!/usr/bin/env bash
# Mock Exam D grader: runs `lab.sh verify` for every question whose
# setup marker exists and totals the weighted score. Questions never
# set up are skipped (not counted as attempted).
set -u

DIR=$(cd "$(dirname "$0")" && pwd)

# qNN weight folder
TABLE="
01 8 q01-broken-controller-manager
02 7 q02-containerd-down
03 6 q03-init-container-stuck
04 6 q04-insufficient-cpu
05 7 q05-gateway-tls
06 6 q06-nodeport-local-traffic
07 6 q07-indexed-job
08 6 q08-sa-token-kubeconfig
09 5 q09-security-context
10 6 q10-hpa-behavior
11 5 q11-secrets-consume
12 6 q12-pv-retain-released
13 5 q13-controlplane-facts
14 5 q14-daemonset-update-strategy
15 5 q15-label-surgery
16 5 q16-replica-canary
17 6 q17-broken-pod-hunt
"

SCORE=0; MAX=0; SKIPPED=0
printf "%-4s %-38s %-9s %s\n" "Q" "Topic" "Weight" "Result"
printf '%.0s-' $(seq 1 66); echo ""

while read -r N W F; do
  [ -z "${N:-}" ] && continue
  if [ ! -f "/tmp/.mockd-q${N}-setup" ]; then
    printf "%-4s %-38s %-9s %s\n" "$N" "$F" "${W}%" "skipped (no setup)"
    SKIPPED=$((SKIPPED+1))
    continue
  fi
  MAX=$((MAX+W))
  if bash "$DIR/$F/lab.sh" verify >/dev/null 2>&1; then
    printf "%-4s %-38s %-9s %s\n" "$N" "$F" "${W}%" "PASS"
    SCORE=$((SCORE+W))
  else
    printf "%-4s %-38s %-9s %s\n" "$N" "$F" "${W}%" "FAIL (run lab.sh verify for details)"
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
