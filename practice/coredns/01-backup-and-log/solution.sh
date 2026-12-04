#!/usr/bin/env bash
# Scenario 01 solution.
# Order matters and is graded: BACKUP, then edit, then restart,
# then prove. A backup taken after the edit fails the pristine check.
set -euo pipefail

# 1. backup FIRST
kubectl get cm coredns -n kube-system -o yaml > /root/coredns-backup.yaml

# 2. add the log plugin. Interactively you would k edit and type
#    "log" under "errors"; scripted, sed inserts after the errors
#    line (4-space indent matches the Corefile block in the CM).
kubectl get cm coredns -n kube-system -o yaml \
  | sed '/^    errors$/a\    log' \
  | kubectl apply -f -

# 3. pods only read the Corefile at start (the CM mount updates,
#    but coredns does not live-reload by default): restart.
kubectl rollout restart deploy/coredns -n kube-system
kubectl rollout status deploy/coredns -n kube-system --timeout=120s

# 4. make a query, then read it back from the logs
kubectl exec resolver -n dnslab -- nslookup kubernetes.default.svc.cluster.local
sleep 2
kubectl logs -n kube-system -l k8s-app=kube-dns --tail=10
echo "done; run: bash lab.sh verify"
