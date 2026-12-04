#!/usr/bin/env bash
# Scenario 04 solution.
# Diagnosis: internal AND external lookups fail -> the server, not
# the upstream. k get deploy -n kube-system -> coredns 0/0.
# (Contrast with the corrupted-Corefile scenario, where internal
# still worked: THAT split is the diagnostic fork for DNS issues.)
set -euo pipefail

kubectl scale deployment coredns -n kube-system --replicas=2
kubectl rollout status deploy/coredns -n kube-system --timeout=120s

kubectl exec resolver -n dnsfix -- nslookup kubernetes.default.svc.cluster.local
echo "done; run: bash lab.sh verify"
