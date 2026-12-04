#!/usr/bin/env bash
# Scenario 04 solution.
# Mechanism: short names are expanded by resolv.conf SEARCH domains.
# Default pod search list: <own-ns>.svc.cluster.local,
# svc.cluster.local, cluster.local. "db" never gets tried in prod;
# "db.prod" matches via svc.cluster.local. dnsConfig.searches
# APPENDS domains to that generated list (with the default
# ClusterFirst policy), per-pod, nothing cluster-wide.
set -euo pipefail

kubectl delete pod client -n tools --force --grace-period=0

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: client
  namespace: tools
spec:
  dnsConfig:
    searches:
    - prod.svc.cluster.local
  containers:
  - name: client
    image: registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3
    command: ["sleep", "3600"]
EOF

kubectl wait --for=condition=Ready pod/client -n tools --timeout=120s

kubectl exec client -n tools -- cat /etc/resolv.conf   # see the appended domain
kubectl exec client -n tools -- nslookup db            # resolves to prod's db now
echo "done; run: bash lab.sh verify"
