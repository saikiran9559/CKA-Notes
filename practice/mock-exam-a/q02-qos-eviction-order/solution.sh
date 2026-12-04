#!/usr/bin/env bash
# Q2 solution.
# Reasoning: under node pressure kubelet evicts in QoS order
#   BestEffort (no requests/limits at all)  <- terminated first
#   Burstable  (some requests, usage can exceed them)
#   Guaranteed (requests == limits for every container)
# So the answer is "the pods with qosClass BestEffort".
#
# Manual route: k -n project-odin describe pod | less -p Requests
# Fast route: print name + qosClass per pod and filter.
set -euo pipefail

kubectl get pods -n project-odin \
  -o jsonpath='{range .items[*]}{.metadata.name} {.status.qosClass}{"\n"}{end}'

kubectl get pods -n project-odin \
  -o jsonpath='{range .items[*]}{.metadata.name} {.status.qosClass}{"\n"}{end}' \
  | awk '$2=="BestEffort"{print $1}' > /opt/course/2/pods-terminated-first.txt

cat /opt/course/2/pods-terminated-first.txt
echo "done; run: bash lab.sh verify"
