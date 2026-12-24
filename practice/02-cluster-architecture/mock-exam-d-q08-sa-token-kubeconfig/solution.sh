#!/usr/bin/env bash
# Q8 solution.
# Three distinct ideas combined:
#   1. built-in ClusterRole (view) + ROLEBINDING = the permissions
#      are defined cluster-wide once, granted namespace-locally.
#      (A ClusterRoleBinding would leak read access cluster-wide
#      and fail the negative checks.)
#   2. kubectl create token = TokenRequest API; short-lived, never
#      stored in a Secret (the legacy SA token Secrets are gone).
#   3. kubeconfig with token credentials instead of client certs.
set -euo pipefail

kubectl -n project-ci create sa ci-bot \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n project-ci create rolebinding ci-bot-view \
  --clusterrole=view --serviceaccount=project-ci:ci-bot \
  --dry-run=client -o yaml | kubectl apply -f -

TOKEN=$(kubectl -n project-ci create token ci-bot --duration=1h)

KC=/opt/course/8/ci-bot.kubeconfig
SERVER=$(kubectl config view -o jsonpath='{.clusters[0].cluster.server}')
kubectl config view --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' \
  | base64 -d > /tmp/q8-ca.crt

kubectl config --kubeconfig="$KC" set-cluster kubernetes \
  --server="$SERVER" --certificate-authority=/tmp/q8-ca.crt --embed-certs=true
kubectl config --kubeconfig="$KC" set-credentials ci-bot --token="$TOKEN"
kubectl config --kubeconfig="$KC" set-context ci-bot@cluster \
  --cluster=kubernetes --user=ci-bot
kubectl config --kubeconfig="$KC" use-context ci-bot@cluster

kubectl --kubeconfig "$KC" auth whoami
kubectl --kubeconfig "$KC" get pods -n project-ci
kubectl --kubeconfig "$KC" auth can-i create pods -n project-ci || true
kubectl --kubeconfig "$KC" auth can-i get pods -n default || true
echo "done; run: bash lab.sh verify"
