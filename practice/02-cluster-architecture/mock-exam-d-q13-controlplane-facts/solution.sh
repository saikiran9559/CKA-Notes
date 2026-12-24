#!/usr/bin/env bash
# Q13 solution.
# The three places cluster facts live, and when to use which:
#   static pod manifests -> the FLAGS components actually run with
#                           (authoritative, works even if the API is down)
#   Node objects         -> per-node runtime facts (podCIDR, versions)
#   kubeadm-config CM    -> what kubeadm was TOLD at init (clusterName,
#                           serviceSubnet); used again at upgrades
set -euo pipefail

SVC=$(grep -o 'service-cluster-ip-range=[^ "]*' /etc/kubernetes/manifests/kube-apiserver.yaml | cut -d= -f2)
POD=$(kubectl get node node01 -o jsonpath='{.spec.podCIDR}')
DATA=$(grep -o 'data-dir=[^ "]*' /etc/kubernetes/manifests/etcd.yaml | cut -d= -f2)
CCA=$(grep -o 'client-cert-auth=[^ "]*' /etc/kubernetes/manifests/etcd.yaml | head -1 | cut -d= -f2)
NAME=$(kubectl -n kube-system get cm kubeadm-config -o jsonpath='{.data.ClusterConfiguration}' \
  | grep '^clusterName:' | awk '{print $2}')

cat > /opt/course/13/cluster-facts.txt <<EOF
service-cidr: ${SVC}
node01-pod-cidr: ${POD}
etcd-data-dir: ${DATA}
etcd-client-cert-auth: ${CCA}
cluster-name: ${NAME}
EOF

cat /opt/course/13/cluster-facts.txt
echo "done; run: bash lab.sh verify"
