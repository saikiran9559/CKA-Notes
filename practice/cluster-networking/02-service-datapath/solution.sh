#!/usr/bin/env bash
# Scenario 02 solution.
# Step zero of ANY service-datapath question: find out who proxies.
#   k get ds -n kube-system    -> kube-proxy ds present? iptables mode.
#                                 only cilium? eBPF kube-proxy replacement.
# Then pick the matching table-reading tool. Backends are ALWAYS
# readable runtime-independently from EndpointSlices.
set -euo pipefail

SVC_IP=$(kubectl get svc web -n dpath -o jsonpath='{.spec.clusterIP}')

if kubectl get ds kube-proxy -n kube-system >/dev/null 2>&1; then
  echo "kube-proxy" > /root/proxy-impl.txt
  # KUBE-SERVICES entry -> KUBE-SVC chain -> KUBE-SEP DNAT lines
  sudo iptables-save | grep -E "dpath/web|$SVC_IP" > /root/rules.txt
else
  echo "cilium" > /root/proxy-impl.txt
  # frontend (ClusterIP:port) -> backend pod IPs, straight from BPF
  kubectl -n kube-system exec ds/cilium -- cilium service list \
    | grep "$SVC_IP" > /root/rules.txt
fi

# backends, the runtime-independent way (works identically on both)
kubectl get endpointslices -n dpath -l kubernetes.io/service-name=web \
  -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' \
  | sed '/^$/d' > /root/backends.txt

cat /root/proxy-impl.txt /root/backends.txt /root/rules.txt
echo "done; run: bash lab.sh verify"
