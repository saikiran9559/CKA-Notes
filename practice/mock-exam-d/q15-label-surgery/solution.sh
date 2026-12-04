#!/usr/bin/env bash
# Q15 solution.
# The four imperative moves, worth typing from muscle memory:
#   bulk add via selector, remove via trailing minus, annotate,
#   and a set-based selector combined with an inequality.
# Exam value: these save minutes compared to editing YAML, and
# selector syntax questions are free points if the forms are known.
set -euo pipefail

# 1. bulk label all frontend pods at once
kubectl -n project-meta label pods -l tier=frontend env=prod

# 2. trailing minus removes a label
kubectl -n project-meta label pod misc-1 tier-

# 3. annotation
kubectl -n project-meta annotate pod be-1 owner=team-blue

# 4. set-based + inequality selector (quotes matter in the shell)
kubectl -n project-meta get pods \
  -l 'tier in (frontend,backend),env!=prod' \
  -o custom-columns=:metadata.name --no-headers \
  > /opt/course/15/selected.txt
cat /opt/course/15/selected.txt

kubectl -n project-meta get pods --show-labels
echo "done; run: bash lab.sh verify"
