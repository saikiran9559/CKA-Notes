#!/usr/bin/env bash
# Q15 solution.
# Exam path:
#   k -n kube-system get cm coredns -o yaml   # see the Corefile
# The rewrite plugin maps the fake suffix onto the real one BEFORE
# the kubernetes plugin answers. Placement matters: rewrite must come
# before the kubernetes block in the server stanza.
# After a ConfigMap change CoreDNS does not hot-reload instantly;
# rollout restart forces it.
set -euo pipefail

# 1. backup (this file alone is enough to fast-recover with kubectl apply)
kubectl -n kube-system get cm coredns -o yaml > /opt/course/15/coredns_backup.yaml

# 2. insert the rewrite line after "ready" (any spot before the
# kubernetes plugin works). In the exam: k -n kube-system edit cm coredns
kubectl -n kube-system get cm coredns -o yaml \
  | sed 's/^\(\s*\)ready$/\1ready\n\1rewrite name suffix .custom-domain .cluster.local/' \
  | kubectl apply -f -

kubectl -n kube-system rollout restart deploy coredns
kubectl -n kube-system rollout status deploy coredns --timeout=120s

# 3. test both domains with full FQDNs
kubectl run q15-test --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup kubernetes.default.svc.custom-domain
kubectl run q15-test2 --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup kubernetes.default.svc.cluster.local

echo "done; run: bash lab.sh verify"
