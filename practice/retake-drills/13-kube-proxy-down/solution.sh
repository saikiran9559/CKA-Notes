#!/usr/bin/env bash
# Drill 13 solution.
# Diagnosis path:
#   curl http://<clusterIP>    -> timeout
#   curl http://<podIP>        -> nginx page
#     => app fine, CNI fine (pod routing works); the VIP layer is
#        dead. VIPs are kube-proxy's iptables/ipvs rules.
#   k -n kube-system get ds,pods | grep kube-proxy
#     -> ds image registry.k8s.io/kube-proxy:v0.0.0-broken,
#        pods ImagePullBackOff
#   iptables-save | grep KUBE-SERVICES   -> chain empty: no programming
# Fix: rollback the DaemonSet; revision 1 carries the correct image
# so nobody has to remember a tag under pressure.
set -euo pipefail

echo "kube-proxy" > /opt/course/r13/component.txt

kubectl -n kube-system rollout history ds/kube-proxy
kubectl -n kube-system rollout undo ds/kube-proxy
kubectl -n kube-system rollout status ds/kube-proxy --timeout=180s

echo "waiting for kube-proxy to resync the service rules (~30s)..."
CIP=$(kubectl -n project-net get svc probe -o jsonpath='{.spec.clusterIP}')
for i in $(seq 1 20); do
  curl -s -m 3 "http://$CIP" >/dev/null 2>&1 && break
  sleep 5
done

curl -s -m 5 "http://$CIP" | head -4
iptables-save | grep -c 'probe' || true
echo "done; run: bash lab.sh verify"
