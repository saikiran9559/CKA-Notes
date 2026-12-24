#!/usr/bin/env bash
# Q14 solution.
# Two tools, one truth:
#   openssl reads the FILE          (works even if the cluster is down)
#   kubeadm certs check-expiration  (reads the same files, nicer table)
# Knowing both matters: in a broken-apiserver scenario only openssl works.
set -euo pipefail

# 1. openssl: just the end date
openssl x509 -noout -enddate -in /etc/kubernetes/pki/apiserver.crt
openssl x509 -noout -enddate -in /etc/kubernetes/pki/apiserver.crt \
  | cut -d= -f2 > /opt/course/14/expiration
cat /opt/course/14/expiration

# 2. cross-check with kubeadm (compare the apiserver row with above)
kubeadm certs check-expiration | grep -w apiserver || true

# 3. the renewal one-liner for exactly this certificate
echo 'kubeadm certs renew apiserver' > /opt/course/14/kubeadm-renew-certs.sh

echo "done; run: bash lab.sh verify"
