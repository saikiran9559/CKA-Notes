#!/usr/bin/env bash
# Scenario 02 solution.
# The revision model IS the lesson:
#   rev 1 = install (6.5.4)
#   rev 2 = upgrade (6.6.0)
#   rev 3 = rollback (6.5.4 again; rollback APPENDS, never rewinds)
set -euo pipefail

# step 1: upgrade KEEPING values. A bare upgrade resets to chart
# defaults and replicaCount would drop back to 1; --reuse-values
# carries the install-time overrides forward.
helm upgrade web podinfo/podinfo \
  --version 6.6.0 \
  -n upgradens \
  --reuse-values \
  --wait --timeout 3m

helm history web -n upgradens          # rev 2: podinfo-6.6.0

# step 2: roll back to the original revision
helm rollback web 1 -n upgradens --wait --timeout 3m

helm history web -n upgradens          # rev 3, description "Rollback to 1"
helm get values web -n upgradens       # replicaCount: 2 still there
echo "done; run: bash lab.sh verify"
