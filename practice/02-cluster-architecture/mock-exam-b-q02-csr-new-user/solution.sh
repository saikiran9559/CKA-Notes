#!/usr/bin/env bash
# Q2 solution.
# The complete docs flow ("Issue a Certificate for a Kubernetes API
# Client Using A CertificateSigningRequest"):
#   key+CSR exist -> CSR object (request = base64 one-liner,
#   signerName kubernetes.io/kube-apiserver-client, usages client auth)
#   -> approve -> cert lands in .status.certificate -> extract
#   -> RBAC for subject kind User -> kubeconfig with embedded certs.
# Trap: forgetting approval; the CSR sits Pending and status.certificate
# stays empty. Another trap: usages must be exactly "client auth" for
# this signer.
set -euo pipefail

REQ=$(base64 < /opt/course/2/jane.csr | tr -d '\n')

kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: jane
spec:
  request: ${REQ}
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400
  usages:
  - client auth
EOF

kubectl certificate approve jane

# the signed cert appears asynchronously; wait briefly
for i in $(seq 1 15); do
  [ -n "$(kubectl get csr jane -o jsonpath='{.status.certificate}')" ] && break
  sleep 2
done
kubectl get csr jane -o jsonpath='{.status.certificate}' | base64 -d > /opt/course/2/jane.crt
openssl x509 -noout -subject -in /opt/course/2/jane.crt

# RBAC for the USER (not a ServiceAccount)
kubectl -n project-jupiter create role jane-access \
  --verb=get --verb=list --verb=watch \
  --resource=pods --resource=deployments \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n project-jupiter create rolebinding jane-access \
  --role=jane-access --user=jane \
  --dry-run=client -o yaml | kubectl apply -f -

# kubeconfig: cluster entry (server + CA from admin.conf), user, context
KC=/opt/course/2/jane.kubeconfig
SERVER=$(kubectl config view -o jsonpath='{.clusters[0].cluster.server}')
kubectl config view --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' \
  | base64 -d > /tmp/q2-ca.crt

kubectl config --kubeconfig="$KC" set-cluster kubernetes \
  --server="$SERVER" --certificate-authority=/tmp/q2-ca.crt --embed-certs=true
kubectl config --kubeconfig="$KC" set-credentials jane \
  --client-certificate=/opt/course/2/jane.crt \
  --client-key=/opt/course/2/jane.key --embed-certs=true
kubectl config --kubeconfig="$KC" set-context jane@cluster \
  --cluster=kubernetes --user=jane
kubectl config --kubeconfig="$KC" use-context jane@cluster

kubectl --kubeconfig "$KC" get pods -n project-jupiter
echo "done; run: bash lab.sh verify"
