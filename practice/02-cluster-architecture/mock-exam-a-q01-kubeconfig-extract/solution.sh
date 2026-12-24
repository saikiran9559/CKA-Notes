#!/usr/bin/env bash
# Q1 solution.
# Exam path: never parse kubeconfig YAML by eye when kubectl can do it.
#   k --kubeconfig <file> config get-contexts -o name   -> context names
#   k --kubeconfig <file> config current-context        -> current one
#   k --kubeconfig <file> config view --raw ...         -> cert data
# The --raw flag matters: without it kubectl REDACTS certificate data.
set -euo pipefail

KC=/opt/course/1/kubeconfig

kubectl --kubeconfig $KC config get-contexts -o name > /opt/course/1/contexts

kubectl --kubeconfig $KC config current-context > /opt/course/1/current-context

# jsonpath filter selects the right user entry; base64 -d restores PEM
kubectl --kubeconfig $KC config view --raw \
  -o jsonpath='{.users[?(@.name=="account-0027@internal")].user.client-certificate-data}' \
  | base64 -d > /opt/course/1/cert

cat /opt/course/1/contexts /opt/course/1/current-context
head -2 /opt/course/1/cert
echo "done; run: bash lab.sh verify"
