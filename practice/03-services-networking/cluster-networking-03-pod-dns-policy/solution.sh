#!/usr/bin/env bash
# Scenario 03 solution.
# Diagnosis: one pod blind, cluster DNS healthy -> compare resolv.conf:
#   k exec control -n dnspol -- cat /etc/resolv.conf
#     -> nameserver 10.96.0.10, search dnspol.svc.cluster.local ...
#   k exec legacy-app -n dnspol -- cat /etc/resolv.conf
#     -> the NODE's resolver, no cluster search domains
# That signature = dnsPolicy: Default (named confusingly; pods'
# actual default is ClusterFirst). The field is immutable: recreate.
set -euo pipefail

kubectl delete pod legacy-app -n dnspol --force --grace-period=0

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: legacy-app
  namespace: dnspol
spec:
  dnsPolicy: ClusterFirst      # or omit the line entirely; same result
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
EOF

kubectl wait --for=condition=Ready pod/legacy-app -n dnspol --timeout=120s
kubectl exec legacy-app -n dnspol -- nslookup db.dnspol.svc.cluster.local
echo "done; run: bash lab.sh verify"
