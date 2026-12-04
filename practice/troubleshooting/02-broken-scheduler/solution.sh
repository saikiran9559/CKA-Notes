#!/usr/bin/env bash
# Scenario 02 solution.
# Diagnosis: pods Pending, describe shows NO events -> scheduler down.
#   k get po -n kube-system | grep sched   -> CrashLoopBackOff
#   k describe po kube-scheduler-... -n kube-system
#     -> "exec: \"kube-schedulerr\": executable file not found"
# Static pod => fix the manifest, kubelet restarts it on save.
set -euo pipefail

sudo sed -i 's|- kube-schedulerr$|- kube-scheduler|' /etc/kubernetes/manifests/kube-scheduler.yaml

echo "waiting for the scheduler to come back and drain the Pending pods..."
sleep 20
kubectl rollout status deploy/sched-test --timeout=120s

kubectl get po -n kube-system | grep scheduler
kubectl get po -l app=sched-test -o wide
echo "done; run: bash lab.sh verify"
