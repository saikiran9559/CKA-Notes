#!/usr/bin/env bash
# Drill 8 solution.
# Three helm subcommands, three different jobs:
#   helm show values  -> read the knobs a chart exposes
#   helm template     -> render YAML locally, NO cluster, NO release
#   helm install      -> render AND apply AND record a release
# The exam's Argo CD task is template-shaped: crds.install=false and
# the rendered YAML applied by hand. Side effect to understand:
# helm list shows NOTHING afterwards, so upgrades/rollbacks are
# yours to manage (that is the GitOps trade-off).
set -euo pipefail

helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

# 2. chart defaults (find the crds: block near the top)
helm show values argo/argo-cd > /opt/course/r8/default-values.yaml
grep -n -A3 '^crds:' /opt/course/r8/default-values.yaml | head -8

# 3. render only
helm template argocd argo/argo-cd \
  --namespace argocd \
  --set crds.install=false \
  > /opt/course/r8/argocd-rendered.yaml

# 4. prove the value took effect
grep -c 'kind: CustomResourceDefinition' /opt/course/r8/argocd-rendered.yaml || echo "0 CRDs: correct"

# 5. apply the rendered manifests
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f /opt/course/r8/argocd-rendered.yaml
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s

# 6. no release exists: helm never installed anything
helm list -A | tee /opt/course/r8/helm-list.txt
echo "done; run: bash lab.sh verify"
