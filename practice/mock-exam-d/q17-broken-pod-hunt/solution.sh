#!/usr/bin/env bash
# Q17 solution.
# Triage logic:
#   sweep:   k get pods -A  -> STATUS column catches everything
#            (CrashLoopBackOff pods have phase Running, so
#             --field-selector=status.phase=Failed alone MISSES them)
#   classify: ownerReferences empty -> standalone, safe to delete,
#             nothing recreates it. Owned by a Job -> evidence;
#             deleting the pod or the Job destroys the postmortem.
set -euo pipefail

# 1. the list, before any mutation
kubectl get pods -A --no-headers \
  | grep -E 'CrashLoopBackOff|ImagePullBackOff|ErrImagePull|Error|Pending|Failed' \
  | awk '{print $1"/"$2}' > /opt/course/17/broken.txt
cat /opt/course/17/broken.txt

# 2. check ownership before deleting
for ENTRY in $(cat /opt/course/17/broken.txt); do
  NS=${ENTRY%%/*}; POD=${ENTRY##*/}
  OWNER=$(kubectl get pod "$POD" -n "$NS" -o jsonpath='{.metadata.ownerReferences[0].kind}' 2>/dev/null)
  if [ -z "$OWNER" ]; then
    echo "standalone -> deleting $ENTRY"
    kubectl delete pod "$POD" -n "$NS"
  else
    echo "owned by $OWNER -> keeping $ENTRY (postmortem)"
  fi
done

kubectl get pods -A | grep -E 'hunt-' || true
echo "done; run: bash lab.sh verify"
