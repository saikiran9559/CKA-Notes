#!/usr/bin/env bash
# Q8 solution.
# The apiserver errors drive the fix, in order:
#   1) "no matches for kind Deployment in version extensions/v1beta1"
#      -> Deployments are apps/v1 only (since K8s 1.16 removed the
#         extensions and apps/v1beta* variants)
#   2) after fixing that: 'spec.selector: Required value'
#      -> apps/v1 made selector mandatory AND immutable; it must
#         match the template labels
# Minimal-change discipline: nothing else in the file is touched.
set -euo pipefail

F=/opt/course/8/legacy-app.yaml

# fix 1: apiVersion
sed -i 's|apiVersion: extensions/v1beta1|apiVersion: apps/v1|' "$F"

# fix 2: insert the required selector above template (keep indentation)
grep -q 'selector:' "$F" || sed -i '/^  replicas: 2$/a\  selector:\n    matchLabels:\n      app: legacy-app' "$F"

cat "$F"
kubectl apply -f "$F"
kubectl rollout status -n project-legacy deploy/legacy-app --timeout=120s
kubectl get deploy -n project-legacy
echo "done; run: bash lab.sh verify"
