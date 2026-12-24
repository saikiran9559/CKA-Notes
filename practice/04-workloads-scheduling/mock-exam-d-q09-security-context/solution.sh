#!/usr/bin/env bash
# Q9 solution.
# Field placement is the graded knowledge:
#   POD level:       runAsUser, runAsGroup, fsGroup (fsGroup exists
#                    ONLY at pod level; it chgrp's volumes and adds
#                    the group to the process)
#   CONTAINER level: allowPrivilegeEscalation, readOnlyRootFilesystem
# readOnlyRootFilesystem makes even /tmp read-only, hence the
# explicit writable emptyDir; that pairing is the production pattern.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secure-runner
  namespace: project-sec
spec:
  securityContext:
    runAsUser: 1000
    runAsGroup: 3000
    fsGroup: 2000
  containers:
  - name: runner
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
    volumeMounts:
    - name: work
      mountPath: /data
  volumes:
  - name: work
    emptyDir: {}
EOF

kubectl -n project-sec wait --for=condition=Ready pod/secure-runner --timeout=120s

kubectl -n project-sec exec secure-runner -- sh -c \
  'id; touch /data/ok && echo "/data writable"; touch /tmp/x 2>/dev/null || echo "/tmp read-only"'
echo "done; run: bash lab.sh verify"
