#!/usr/bin/env bash
# Q14 solution.
# Chain: kubelet exposes resource stats -> metrics-server scrapes
# all kubelets -> registers APIService v1beta1.metrics.k8s.io ->
# kubectl top / HPA read it.
# Playground quirk (and real-world kubeadm quirk): the kubelet
# serving certs are self-signed, so metrics-server refuses to scrape
# until --kubelet-insecure-tls (lab-grade) or proper serving certs
# (production-grade) are configured. The log line that gives it
# away: "x509: cannot validate certificate".
set -euo pipefail

kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# add the flag; a JSON patch appends to the args array
kubectl -n kube-system patch deploy metrics-server --type json -p '[
  {"op": "add",
   "path": "/spec/template/spec/containers/0/args/-",
   "value": "--kubelet-insecure-tls"}
]'
kubectl -n kube-system rollout status deploy/metrics-server --timeout=180s

echo "waiting for the APIService and the first scrape (~60s)..."
for i in $(seq 1 40); do
  kubectl top node >/dev/null 2>&1 && break
  sleep 5
done

kubectl top node | tee /opt/course/14/top-nodes.txt

kubectl top pod -n kube-system --sort-by=memory --no-headers \
  | head -2 | awk '{print $1}' > /opt/course/14/top-pods.txt
cat /opt/course/14/top-pods.txt

echo "done; run: bash lab.sh verify"
