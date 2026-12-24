#!/usr/bin/env bash
# Scenario 02 solution: three hunts, three one-liners.
set -euo pipefail

# 1. list every deployment's ns+image cluster-wide, grep the needle.
#    Images live in .spec.template.spec..., NOT .spec directly;
#    that path is the thing to memorize here.
kubectl get deploy -A \
  -o custom-columns="NS:.metadata.namespace,IMAGE:.spec.template.spec.containers[0].image" \
  | grep "nginx:1.19.1"
echo "west" > /root/old-image-ns.txt
# fully scripted alternative (no eyeballing):
# kubectl get deploy -A -o jsonpath='{range .items[?(@.spec.template.spec.containers[0].image=="nginx:1.19.1")]}{.metadata.namespace}{end}' > /root/old-image-ns.txt

# 2. a single field from a single object = jsonpath, no items[]
kubectl get po target-pod -n east -o jsonpath='{.spec.nodeName}' > /root/node.txt

# 3. count = filter + --no-headers + wc -l (without --no-headers the
#    header row inflates the count by one, a classic lost point)
kubectl get po -A -l team=ops --no-headers | wc -l | tr -d ' ' > /root/count.txt

for f in old-image-ns node count; do echo "--- $f.txt"; cat /root/$f.txt; done
echo "done; run: bash lab.sh verify"
