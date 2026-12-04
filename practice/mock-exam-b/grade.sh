#!/usr/bin/env bash
# Mock Exam B grader: runs `lab.sh verify` for every question whose
# setup marker exists and totals the weighted score. Questions never
# set up are skipped (not counted as attempted).
set -u

DIR=$(cd "$(dirname "$0")" && pwd)

# qNN weight folder
TABLE="
01 8 q01-cluster-upgrade
02 7 q02-csr-new-user
03 7 q03-pdb-drain-blocked
04 6 q04-native-sidecar
05 6 q05-httproute-canary
06 6 q06-statefulset-headless-dns
07 7 q07-helm-lifecycle
08 6 q08-crd-custom-resources
09 5 q09-priorityclass
10 5 q10-immutable-configmap
11 6 q11-rollout-undo-strategy
12 5 q12-ephemeral-volume
13 5 q13-cni-csi-cri-facts
14 5 q14-ingress-tls
15 6 q15-events-crictl
16 5 q16-service-fix-externalname
17 5 q17-quota-limitrange
"

SCORE=0; MAX=0; SKIPPED=0
printf "%-4s %-36s %-9s %s\n" "Q" "Topic" "Weight" "Result"
printf '%.0s-' $(seq 1 64); echo ""

while read -r N W F; do
  [ -z "${N:-}" ] && continue
  if [ ! -f "/tmp/.mockb-q${N}-setup" ]; then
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
