#!/usr/bin/env bash
# Q10 solution.
# The mental model being graded: a ClusterIP is NOT an interface or
# a process; it exists only as iptables (or ipvs/nftables) rules
# that kube-proxy programs on EVERY node. Create a service -> rules
# appear; delete it -> kube-proxy garbage-collects them.
set -euo pipefail

# 1. the configured mode (empty string = default iptables on Linux)
MODE=$(kubectl -n kube-system get cm kube-proxy -o jsonpath='{.data.config\.conf}' \
  | grep '^mode:' | awk '{print $2}' | tr -d '"')
[ -z "$MODE" ] && MODE=iptables
echo "$MODE" > /opt/course/10/mode.txt
cat /opt/course/10/mode.txt

# 2. workload + service
kubectl -n project-proxy create deployment probe-web --image=nginx:1-alpine --replicas=1
kubectl rollout status -n project-proxy deploy/probe-web --timeout=120s
kubectl -n project-proxy expose deployment probe-web --port=80
sleep 5    # give kube-proxy a sync round

CIP=$(kubectl -n project-proxy get svc probe-web -o jsonpath='{.spec.clusterIP}')
echo "ClusterIP: $CIP"

# 3. the rules mentioning that ClusterIP
iptables-save | grep "$CIP" > /opt/course/10/rules.txt
cat /opt/course/10/rules.txt

# 4. delete and prove the rules vanish
kubectl -n project-proxy delete svc probe-web
sleep 8
echo '--- after delete ---' >> /opt/course/10/rules.txt
iptables-save | grep "$CIP" >> /opt/course/10/rules.txt || true

cat /opt/course/10/rules.txt
echo "done; run: bash lab.sh verify"
