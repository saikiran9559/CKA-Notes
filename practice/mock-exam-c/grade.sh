#!/usr/bin/env bash
# Mock Exam C grader: runs `lab.sh verify` for every question whose
# setup marker exists and totals the weighted score. Questions never
# set up are skipped (not counted as attempted).
set -u

DIR=$(cd "$(dirname "$0")" && pwd)

# qNN weight folder
TABLE="
01 8 q01-broken-apiserver
02 7 q02-crashloop-logs
03 6 q03-kubectl-debug
04 6 q04-taints-dedicated-node
05 6 q05-cronjob-controls
06 6 q06-blue-green-switch
07 6 q07-probes-gating
08 5 q08-deprecated-apis
09 7 q09-np-default-deny
10 5 q10-kube-proxy-iptables
11 5 q11-pod-dns-config
12 6 q12-storage-migration-job
13 5 q13-image-pull-secret
14 6 q14-metrics-server
15 6 q15-kubelet-maxpods
16 6 q16-clusterrole-forbidden
17 4 q17-join-token
"

SCORE=0; MAX=0; SKIPPED=0
printf "%-4s %-36s %-9s %s\n" "Q" "Topic" "Weight" "Result"
printf '%.0s-' $(seq 1 64); echo ""

while read -r N W F; do
  [ -z "${N:-}" ] && continue
  if [ ! -f "/tmp/.mockc-q${N}-setup" ]; then
    printf "%-4s %-36s %-9s %s\n" "$N" "$F" "${W}%" "skipped (no setup)"
    SKIPPED=$((SKIPPED+1))
    continue
  fi
  MAX=$((MAX+W))
  if bash "$DIR/$F/lab.sh" verify >/dev/null 2>&1; then
    printf "%-4s %-36s %-9s %s\n" "$N" "$F" "${W}%" "PASS"
    SCORE=$((SCORE+W))
  else
    printf "%-4s %-36s %-9s %s\n" "$N" "$F" "${W}%" "FAIL (run lab.sh verify for details)"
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
