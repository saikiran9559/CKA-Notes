#!/usr/bin/env bash
# Q16 solution.
# Exam path: k run multi-container-playground --image=nginx:1-alpine
#   --dry-run=client -o yaml > 16.yaml, then add the two busybox
# containers, the emptyDir volume and the downward-API env var.
# "not persisted + not shared with other pods" always means emptyDir.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: multi-container-playground
  namespace: default
spec:
  containers:
  - name: c1
    image: nginx:1-alpine
    env:
    - name: MY_NODE_NAME
      valueFrom:
        fieldRef:
          fieldPath: spec.nodeName     # downward API, never hardcode
    volumeMounts:
    - name: vol
      mountPath: /vol
  - name: c2
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date >> /vol/date.log; sleep 1; done"]
    volumeMounts:
    - name: vol
      mountPath: /vol
  - name: c3
    image: busybox:1.36
    command: ["sh", "-c", "tail -f /vol/date.log"]
    volumeMounts:
    - name: vol
      mountPath: /vol
  volumes:
  - name: vol
    emptyDir: {}
EOF

kubectl wait --for=condition=Ready pod/multi-container-playground --timeout=120s
kubectl exec multi-container-playground -c c1 -- sh -c 'echo MY_NODE_NAME=$MY_NODE_NAME'
kubectl logs multi-container-playground -c c3 --tail=3
echo "done; run: bash lab.sh verify"
