#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# helm/01-repo-search-install - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: ensures helm exists, removes any previous
# attempt (repo entry AND release) so the task starts from zero.
set -euo pipefail

echo "🔧 Setting up helm scenario 01..."

if ! command -v helm >/dev/null 2>&1; then
  echo "⏳ helm not found; installing..."
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi
helm version --short

# reset previous attempts
helm uninstall web -n helmdrill 2>/dev/null || true
kubectl delete namespace helmdrill --ignore-not-found 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true

# prove the starting state: no podinfo repo registered
if helm repo list 2>/dev/null | grep -q podinfo; then
  echo "❌ ERROR: podinfo repo still registered; reset failed."
  exit 1
fi

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying helm scenario 01 ==="

URL=$(helm repo list 2>/dev/null | awk '$1=="podinfo"{print $2}')
check "repo podinfo registered with the right URL" "$URL" "https://stefanprodan.github.io/podinfo"

STATUS=$(helm list -n helmdrill -f '^web$' -o json 2>/dev/null | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
check "release web deployed in helmdrill" "$STATUS" "deployed"

CHART=$(helm list -n helmdrill -f '^web$' -o json 2>/dev/null | grep -o '"chart":"[^"]*"' | cut -d'"' -f4)
check "chart version podinfo-6.5.4" "$CHART" "podinfo-6.5.4"

VAL=$(helm get values web -n helmdrill 2>/dev/null | grep replicaCount | awk '{print $2}')
check "override recorded in helm values (not kubectl scale)" "$VAL" "2"

# chart fullname convention: deployment is <release>-podinfo; query by
# name, never by guessed chart labels (podinfo labels with the fullname)
REPLICAS=$(kubectl get deploy web-podinfo -n helmdrill -o jsonpath='{.spec.replicas}' 2>/dev/null)
check "deployment runs 2 replicas" "$REPLICAS" "2"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup
set -u
echo "🧹 Cleaning up helm scenario 01..."
helm uninstall web -n helmdrill 2>/dev/null || true
kubectl delete namespace helmdrill --ignore-not-found 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true
echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
