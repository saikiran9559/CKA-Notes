#!/usr/bin/env bash
# Q4 solution.
# Native sidecar = initContainers entry with restartPolicy: Always
# (GA v1.33). Why not a second regular container? A sidecar in
# initContainers is guaranteed to start BEFORE the app container,
# stops AFTER it, and does not block Job completion. The exam wording
# "init container that keeps running" always means this pattern.
set -euo pipefail

kubectl -n project-mercury patch deploy cleaner --type merge -p '
spec:
  template:
    spec:
      initContainers:
      - name: logger
        image: busybox:1.36
        command: ["sh", "-c", "tail -n+1 -f /var/log/cleaner/cleaner.log"]
        restartPolicy: Always          # <- this one field makes it a sidecar
        volumeMounts:
        - name: logs
          mountPath: /var/log/cleaner
'

kubectl rollout status -n project-mercury deploy/cleaner --timeout=120s

POD=$(kubectl get pod -n project-mercury -l app=cleaner \
  -o jsonpath='{.items[?(@.status.phase=="Running")].metadata.name}' | awk '{print $1}')
kubectl logs -n project-mercury "$POD" -c logger --tail=5
echo "done; run: bash lab.sh verify"
