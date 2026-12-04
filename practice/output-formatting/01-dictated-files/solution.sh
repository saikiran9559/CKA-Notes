#!/usr/bin/env bash
# Scenario 01 solution: one line per file, each a cheatsheet pattern.
set -euo pipefail

# 1. BARE names: custom-columns with an EMPTY header + --no-headers
#    kills both the header row and the pod/ prefix in one move.
#    (-o name would need: | cut -d/ -f2)
kubectl get po -n query -l tier=web \
  -o custom-columns=:metadata.name --no-headers > /root/web-pods.txt

# 2. headers ARE the column names you type; they come out verbatim
kubectl get po -n query \
  -o custom-columns="NAME:.metadata.name,IMAGE:.spec.containers[0].image" > /root/images.txt

# 3. jsonpath over the node LIST: .items[*] walks every node
kubectl get no -o jsonpath='{.items[*].status.nodeInfo.osImage}' > /root/os.txt

# 4. sort-by puts OLDEST FIRST, so head -1 is the oldest; tail -1
#    would be the newest, the classic off-by-direction mistake
kubectl get po -n query --sort-by=.metadata.creationTimestamp \
  -o custom-columns=:metadata.name --no-headers | head -1 > /root/oldest.txt

for f in web-pods images os oldest; do echo "--- $f.txt"; cat /root/$f.txt; done
echo "done; run: bash lab.sh verify"
