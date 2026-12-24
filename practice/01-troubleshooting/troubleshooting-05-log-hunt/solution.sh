#!/usr/bin/env bash
# Scenario 05 solution.
set -euo pipefail

# task 1: filter ERROR lines
kubectl logs app-logger -n loghunt | grep ERROR > /root/errors.txt
wc -l /root/errors.txt

# task 2: the RESTARTS column exposes the crash-looper
kubectl get po -n loghunt
echo "web-2" > /root/broken.txt

# task 3: WHY it dies: -p = previous (crashed) container's output
kubectl logs web-2 -n loghunt -p || true
kubectl describe po web-2 -n loghunt | grep -A4 "Last State" || true
# -> "FATAL: config /etc/web/app.conf missing", exit code 1

echo "done; run: bash lab.sh verify"
