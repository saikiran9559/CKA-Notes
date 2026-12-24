#!/usr/bin/env bash
# Scenario 01 solution.
# Record shape: <svc>.<ns>.svc.<cluster-domain>, domain default
# cluster.local. nslookup of the SHORT name prints the canonical
# FQDN it expanded to, so the cluster tells you the answer.
set -euo pipefail

kubectl exec resolver -n dnsrec -- nslookup api     # shows api.dnsrec.svc.cluster.local
echo "api.dnsrec.svc.cluster.local" > /root/fqdn.txt

# headless: one A record per READY pod; count the Address lines
# (the first Address line is the DNS server itself: filter it out
# by counting only lines AFTER the Name: line)
kubectl exec resolver -n dnsrec -- nslookup api-headless \
  | awk '/^Name:/{f=1} f && /^Address/{c++} END{print c}' > /root/headless-count.txt
cat /root/headless-count.txt

# the DNS service IP: same value three ways: kube-dns svc,
# resolv.conf in any pod, kubelet's clusterDNS config
kubectl get svc kube-dns -n kube-system -o jsonpath='{.spec.clusterIP}' > /root/dns-ip.txt
kubectl exec resolver -n dnsrec -- cat /etc/resolv.conf | head -2

echo "done; run: bash lab.sh verify"
