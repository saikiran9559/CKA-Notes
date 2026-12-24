#!/usr/bin/env bash
# Drill 2-2 solution.
# Diagnosis path:
#   kubectl exec -n nodedns dns-check -- nslookup kubernetes.default.svc.cluster.local
#     -> times out (connection timed out; no servers could be reached)
#   kubectl -n kube-system get pods -l k8s-app=kube-dns   -> Running, so
#     CoreDNS itself is fine; a pod on controlplane resolves OK
#   kubectl exec -n nodedns dns-check -- cat /etc/resolv.conf
#     -> nameserver 10.96.0.99
#   kubectl -n kube-system get svc kube-dns
#     -> ClusterIP 10.96.0.10. MISMATCH: the pod was handed a dead IP.
#   Who writes pod resolv.conf? The KUBELET on the pod's node, from
#   clusterDNS in /var/lib/kubelet/config.yaml, at POD CREATION.
#   So: node01's kubelet config is wrong, and fixing it does NOT heal
#   existing pods; they keep the resolv.conf they were born with.
set -euo pipefail

DNS_IP=$(kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}')
echo "kube-dns ClusterIP: $DNS_IP"
kubectl exec -n nodedns dns-check -- cat /etc/resolv.conf

# 1. fix the kubelet config on node01 and restart the kubelet
ssh -o StrictHostKeyChecking=no node01 \
  "sed -i 's|- 10.96.0.99|- ${DNS_IP}|' /var/lib/kubelet/config.yaml \
   && systemctl restart kubelet"

# 2. the trap: recreate the pod; resolv.conf is immutable per sandbox
kubectl delete pod dns-check -n nodedns --wait=true
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: dns-check
  namespace: nodedns
spec:
  nodeName: node01
  containers:
  - name: main
    image: registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3
    command: ["sleep", "3600"]
EOF
kubectl wait --for=condition=Ready pod/dns-check -n nodedns --timeout=120s

# 3. proof: full FQDN (this image's nslookup also walks search
# domains, but FQDN works everywhere; busybox's does not walk them)
kubectl exec -n nodedns dns-check -- nslookup kubernetes.default.svc.cluster.local
echo "done; run: bash lab.sh verify"
