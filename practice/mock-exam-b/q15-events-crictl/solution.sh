#!/usr/bin/env bash
# Q15 solution.
# The two recovery paths this question contrasts:
#   kubectl delete pod  -> the REPLICASET notices a missing pod and
#                          creates a NEW one (new name, Scheduled event)
#   crictl rm container -> the KUBELET notices the dead container and
#                          restarts it IN the same pod (restartCount+1,
#                          no Scheduled event, same pod name)
set -euo pipefail

# 1. the sorted events command
cat > /opt/course/15/events.sh <<'EOF'
kubectl get events -A --sort-by=.metadata.creationTimestamp
EOF
sh /opt/course/15/events.sh | tail -5

# 2. kill the POD, capture the resulting events
POD=$(kubectl get pod -l app=event-dummy -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD"
kubectl rollout status deploy/event-dummy --timeout=120s
sleep 3
sh /opt/course/15/events.sh > /opt/course/15/pod-kill.log

# 3. kill only the CONTAINER on node01 with crictl
NEWPOD=$(kubectl get pod -l app=event-dummy -o jsonpath='{.items[0].metadata.name}')
ssh -o StrictHostKeyChecking=no node01 \
  "CID=\$(crictl ps --name nginx -q | head -1); crictl stop \$CID && crictl rm \$CID"
sleep 10
sh /opt/course/15/events.sh > /opt/course/15/container-kill.log
kubectl get pod "$NEWPOD"      # same pod, RESTARTS incremented

# 4. the one-line findings
cat > /opt/course/15/finding.txt <<'EOF'
pod delete: the ReplicaSet created a brand-new pod (new name, Scheduled event).
container kill: the kubelet restarted the container inside the SAME pod (restartCount +1, no scheduling).
EOF

echo "done; run: bash lab.sh verify"
