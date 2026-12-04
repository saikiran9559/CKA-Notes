#!/usr/bin/env bash
# Q7 solution.
# Exam path: there is no `kubectl create daemonset`, so either
#   a) k create deploy ds-important ... --dry-run=client -o yaml,
#      then: kind: DaemonSet, drop replicas/strategy/status, or
#   b) docs search "daemonset" and copy the example (it already
#      contains the control-plane toleration, which is the trap here).
# Without the toleration the DS runs on workers only and the
# "all nodes" requirement fails.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: ds-important
  namespace: project-tiger
  labels:
    id: ds-important
    uuid: 18426a0b-5f59-4e10-923f-c0e078e82462
spec:
  selector:
    matchLabels:
      id: ds-important
      uuid: 18426a0b-5f59-4e10-923f-c0e078e82462
  template:
    metadata:
      labels:
        id: ds-important
        uuid: 18426a0b-5f59-4e10-923f-c0e078e82462
    spec:
      tolerations:                          # the decisive part:
      - key: node-role.kubernetes.io/control-plane
        operator: Exists
        effect: NoSchedule
      containers:
      - name: ds-important
        image: httpd:2-alpine
        resources:
          requests:
            cpu: 10m
            memory: 10Mi
EOF

kubectl rollout status ds/ds-important -n project-tiger --timeout=120s
kubectl get pods -n project-tiger -l id=ds-important -o wide
echo "done; run: bash lab.sh verify"
