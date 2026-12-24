#!/usr/bin/env bash
# Scenario 05 solution.
# Diagnosis path:
#   helm list -A                      -> payments: deployed. Misleading:
#                                        helm status = last helm op OK,
#                                        it never watches pod health.
#   kubectl get pods -n pay-prod      -> ImagePullBackOff on both pods
#   kubectl describe pod ...          -> pulling ...podinfo:6.5.99, 404
#   helm get values payments -n ...   -> image.tag: 6.5.99 (the root
#                                        cause came in as a VALUE)
#   helm history payments -n pay-prod -> only revision 1: the release
#                                        was INSTALLED broken, so there
#                                        is no good revision to roll
#                                        back to. The fix is an upgrade
#                                        with a corrected value.
set -euo pipefail

# 1. the listing monitoring asked for
helm list -A > /root/releases.txt

# 2. see the contradiction and the root cause for yourself
kubectl get pods -n pay-prod
helm get values payments -n pay-prod
helm history payments -n pay-prod

# 3. the fix. Both flags matter:
#    --reuse-values: plain upgrade RESETS values to chart defaults,
#      which would silently drop replicaCount back to 1
#    --version 6.5.4: omitting it jumps the chart to the repo's
#      newest version, failing the "chart stays 6.5.4" requirement
helm upgrade payments podinfo/podinfo -n pay-prod \
  --version 6.5.4 \
  --reuse-values \
  --set image.tag=6.5.4

kubectl rollout status deploy payments-podinfo -n pay-prod --timeout=120s
helm history payments -n pay-prod   # revision 2 = the fix

echo "done; run: bash lab.sh verify"
