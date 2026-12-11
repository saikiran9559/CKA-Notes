#!/usr/bin/env bash
# Drill 5 solution.
# Diagnosis path, bottom-up:
#   crictl ps -a | grep -E 'etcd|apiserver'
#     -> BOTH keep restarting. Which one is cause, which effect?
#   apiserver log (/var/log/pods/kube-system_kube-apiserver*/...):
#     -> "transport: Error while dialing: ... 127.0.0.1:2379:
#         connect: connection refused"  = cannot reach ETCD (symptom)
#   etcd log (/var/log/pods/kube-system_etcd*/etcd/*.log):
#     -> "open /etc/kubernetes/pki/etcd/server-prod.crt:
#         no such file or directory"    = ROOT CAUSE
# Rule of thumb: the component complaining about its OWN files is
# the root cause; components complaining about CONNECTIONS are
# downstream victims.
set -euo pipefail

echo "etcd" > /opt/course/r5/root-cause.txt

grep 'server-prod.crt' /etc/kubernetes/manifests/etcd.yaml > /opt/course/r5/fault.txt
cat /opt/course/r5/fault.txt

sed -i 's|--cert-file=/etc/kubernetes/pki/etcd/server-prod.crt|--cert-file=/etc/kubernetes/pki/etcd/server.crt|' \
  /etc/kubernetes/manifests/etcd.yaml

echo "waiting for etcd, then the apiserver (can take ~90s)..."
for i in $(seq 1 45); do
  timeout 5 kubectl get nodes >/dev/null 2>&1 && break
  sleep 3
done

kubectl get nodes
kubectl -n kube-system get pods | grep -E 'etcd|apiserver'
echo "done; run: bash lab.sh verify"
