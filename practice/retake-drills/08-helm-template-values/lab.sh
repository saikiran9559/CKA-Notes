#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/08-helm-template-values - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 8: helm template pipeline..."

if ! command -v helm >/dev/null 2>&1; then
  echo "❌ ERROR: helm not installed on this playground."
  echo "   Install: curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash"
  exit 1
fi

helm repo remove argo 2>/dev/null || true
kubectl delete namespace argocd --ignore-not-found --wait=false 2>/dev/null || true
mkdir -p /opt/course/r8
rm -f /opt/course/r8/default-values.yaml /opt/course/r8/argocd-rendered.yaml /opt/course/r8/helm-list.txt

touch /tmp/.retake-r8-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Drill 8 ==="

F=/opt/course/r8/default-values.yaml
if [ -s "$F" ] && grep -q 'crds:' "$F"; then
  ok "default-values.yaml holds the chart defaults"
else
  bad "default-values.yaml missing or not helm show values output"
fi

F=/opt/course/r8/argocd-rendered.yaml
if [ -s "$F" ] && grep -q 'kind: Deployment' "$F" && grep -q 'argocd-server' "$F"; then
  ok "argocd-rendered.yaml is rendered chart output"
  if grep -q 'kind: CustomResourceDefinition' "$F"; then
    bad "rendered file still contains CRDs; crds.install=false missing"
  else
    ok "rendered file is free of CRD objects"
  fi
else
  bad "argocd-rendered.yaml missing or not the rendered argo-cd chart"
fi

READY=$(kubectl -n argocd get deploy argocd-server -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
[ "${READY:-0}" -ge 1 ] && ok "argocd-server ready in namespace argocd" \
                        || bad "argocd-server not ready (got: '${READY:-absent}')"

if helm list -A 2>/dev/null | grep -q 'argocd'; then
  bad "a Helm RELEASE named argocd exists; the task was template+apply, not install"
else
  ok "no Helm release argocd (template+apply confirmed)"
fi
F=/opt/course/r8/helm-list.txt
if [ -f "$F" ] && ! grep -q 'argocd' "$F"; then
  ok "helm-list.txt captured the empty release list"
else
  bad "helm-list.txt missing or shows an argocd release"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 8..."
kubectl delete namespace argocd --ignore-not-found 2>/dev/null || true
helm repo remove argo 2>/dev/null || true
rm -rf /opt/course/r8 || true
rm -f /tmp/.retake-r8-setup || true
echo "✅ Drill 8 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
