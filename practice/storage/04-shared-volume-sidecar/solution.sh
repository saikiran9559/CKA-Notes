#!/usr/bin/env bash
# Scenario 04 solution.
# Both commands are stock patterns (12-commands-and-args.md):
# shell form = EXACTLY three array items, script is ONE string.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: content-pod
  namespace: sharens
spec:
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "while true; do echo $(date) generated >> /data/out.log; sleep 2; done"]
    volumeMounts:
    - name: shared
      mountPath: /data
  - name: reader
    image: busybox:1.36
    command: ["sh", "-c", "tail -F /data/out.log"]
    volumeMounts:
    - name: shared
      mountPath: /data
  volumes:
  - name: shared
    emptyDir: {}
EOF

kubectl wait --for=condition=Ready pod/content-pod -n sharens --timeout=120s

# the proof the question asks for
sleep 4
kubectl logs content-pod -n sharens -c reader --tail=3

echo "done; run: bash lab.sh verify"
