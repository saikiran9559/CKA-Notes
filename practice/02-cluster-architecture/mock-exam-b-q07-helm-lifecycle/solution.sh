#!/usr/bin/env bash
# Q7 solution.
# Lifecycle facts the exam expects:
#   - helm history revisions: 1 = install, 2 = upgrade,
#     3 = the ROLLBACK (a rollback creates a NEW revision that copies
#     revision 1; it does not delete revision 2)
#   - plain 'helm upgrade' RESETS values to chart defaults; keep
#     custom values with --reuse-values or by re-passing --set
#   - workload names come from the chart's fullname helper; podinfo
#     collapses <release>-<chart> to just the release name when the
#     release already contains "podinfo" (here: deploy web-podinfo).
#     When unsure, read it from: helm -n NS get manifest RELEASE
set -euo pipefail

helm repo add podinfo https://stefanprodan.github.io/podinfo
helm repo update

helm -n project-helm install web-podinfo podinfo/podinfo \
  --version 6.7.0 --set replicaCount=2 --wait

helm -n project-helm upgrade web-podinfo podinfo/podinfo \
  --version 6.7.1 --reuse-values --wait        # --reuse-values keeps replicaCount=2

helm -n project-helm rollback web-podinfo 1 --wait

helm -n project-helm history web-podinfo | tee /opt/course/7/history.txt
helm -n project-helm get values web-podinfo
kubectl -n project-helm get deploy
echo "done; run: bash lab.sh verify"
