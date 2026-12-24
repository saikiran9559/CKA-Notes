#!/usr/bin/env bash
# Scenario 02 solution.
# Mechanism: the rewrite plugin edits the QUERY NAME before the
# kubernetes plugin looks it up, so web.dnstest.custom-domain
# becomes web.dnstest.svc.cluster.local internally and gets that
# answer. suffix mode = swap the ending; nothing else changes.
set -euo pipefail

# 1. backup FIRST (graded as pristine)
kubectl get cm coredns -n kube-system -o yaml > /root/coredns-backup.yaml

# 2. insert the rewrite near the top of the .:53 block. Interactively:
#    k edit cm coredns -n kube-system and type the line under errors.
kubectl get cm coredns -n kube-system -o yaml \
  | sed '/^    errors$/a\    rewrite name suffix .custom-domain .svc.cluster.local' \
  | kubectl apply -f -

# 3. coredns reads the Corefile at start: restart to load it
kubectl rollout restart deploy/coredns -n kube-system
kubectl rollout status deploy/coredns -n kube-system --timeout=120s

# 4. prove both directions: custom name works, standard names intact
kubectl exec resolver -n dnstest -- nslookup web.dnstest.custom-domain
kubectl get svc web -n dnstest -o jsonpath='{.spec.clusterIP}{"\n"}'
kubectl exec resolver -n dnstest -- nslookup kubernetes.default.svc.cluster.local >/dev/null && echo "standard names OK"
echo "done; run: bash lab.sh verify"
