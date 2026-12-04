#!/usr/bin/env bash
# Q11 solution.
# dnsPolicy None = "kubelet, write EXACTLY my dnsConfig into
# resolv.conf, nothing else". The other policies for reference:
# ClusterFirst (default, cluster DNS + search domains), Default
# (inherit the NODE's resolv.conf). With None you own the whole
# file, which also means: forget the searches and short names die.
set -euo pipefail

DNSIP=$(kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}')
echo "cluster DNS Service IP: $DNSIP"

kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: resolver
  namespace: project-dns
spec:
  dnsPolicy: "None"
  dnsConfig:
    nameservers:
    - ${DNSIP}
    searches:
    - project-dns.svc.cluster.local
    - svc.cluster.local
    - cluster.local
    options:
    - name: ndots
      value: "2"            # string, not integer
  containers:
  - name: resolver
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
EOF

kubectl -n project-dns wait --for=condition=Ready pod/resolver --timeout=120s

kubectl -n project-dns exec resolver -- cat /etc/resolv.conf \
  | tee /opt/course/11/resolv.conf

kubectl -n project-dns exec resolver -- nslookup kubernetes.default.svc.cluster.local
echo "done; run: bash lab.sh verify"
