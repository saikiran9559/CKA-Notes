#!/usr/bin/env bash
# Drill 4 solution.
# The generic operator-inventory toolkit (works for ANY operator):
#   k get crd | grep <project>            -> what types it added
#   k api-resources --api-group=<group>   -> names/shortnames/scope
#   k explain <kind>.spec...              -> field docs from the CRD schema
#   k get <kind> -o custom-columns=...    -> report exactly the fields asked
# cert-manager specifics: ClusterIssuer is cluster-scoped, Certificate
# namespaced; the selfSigned issuer signs instantly, so Ready flips in
# seconds once the webhook admits the resources.
set -euo pipefail

# 1. the CRDs of both cert-manager groups
kubectl get crd -o name | grep 'cert-manager.io' | cut -d/ -f2 \
  > /opt/course/r4/crds.txt
cat /opt/course/r4/crds.txt

# 2. the api group listing
kubectl api-resources --api-group=cert-manager.io \
  > /opt/course/r4/api-resources.txt
cat /opt/course/r4/api-resources.txt

# 3. field documentation straight from the CRD schema
kubectl explain certificate.spec.subject > /opt/course/r4/subject-doc.txt
head -5 /opt/course/r4/subject-doc.txt

# 4. issuer + certificate (YAML shapes from cert-manager "SelfSigned" docs)
kubectl apply -f - <<'EOF'
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: selfsigned-issuer
spec:
  selfSigned: {}
---
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: web-cert
  namespace: project-tls
spec:
  secretName: web-cert-tls
  duration: 2160h
  dnsNames:
  - web.example.local
  issuerRef:
    name: selfsigned-issuer
    kind: ClusterIssuer
EOF

echo "waiting for the certificate to be issued..."
kubectl -n project-tls wait --for=condition=Ready certificate/web-cert --timeout=120s
kubectl -n project-tls get certificate,secret

# 5. custom-columns report across all namespaces
kubectl get certificate -A \
  -o custom-columns=NAME:.metadata.name,SECRET:.spec.secretName \
  > /opt/course/r4/certs.txt
cat /opt/course/r4/certs.txt
echo "done; run: bash lab.sh verify"
