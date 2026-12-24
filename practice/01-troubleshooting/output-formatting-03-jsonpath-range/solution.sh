#!/usr/bin/env bash
# Scenario 03 solution: the three jsonpath shapes worth owning.
set -euo pipefail

# 1. THE range loop. Anatomy:
#    {range .items[*]}  start loop over the list
#    {.metadata.name}   field (relative to the current item)
#    {" "}              LITERAL separator, its own chunk
#    {.status.qosClass} second field
#    {"\n"}             newline per item, or everything lands on one line
#    {end}              close the loop (forgetting it = error)
kubectl get po -n audit -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.qosClass}{"\n"}{end}' > /root/qos.txt

# 2. same loop; containers[*] inside the range emits ALL images of
#    the current pod, space-joined automatically
kubectl get po -n audit -o jsonpath='{range .items[*]}{.metadata.name}{": "}{.spec.containers[*].image}{"\n"}{end}' > /root/pod-images.txt

# 3. filter expression. Quoting: single quotes OUTSIDE let the double
#    quotes inside survive the shell untouched. With double quotes
#    outside you would need \" escapes (the killer.sh screenshots
#    use that form; both work, pick one and drill it).
kubectl get po -n audit -o jsonpath='{.items[?(@.status.qosClass=="Burstable")].metadata.name}' > /root/burstable.txt
echo >> /root/burstable.txt     # jsonpath emits no trailing newline

for f in qos pod-images burstable; do echo "--- $f.txt"; cat /root/$f.txt; done
echo "done; run: bash lab.sh verify"
