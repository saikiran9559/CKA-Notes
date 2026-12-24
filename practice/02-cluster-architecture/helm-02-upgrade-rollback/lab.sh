#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# helm/02-upgrade-rollback - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: installs the baseline release at 6.5.4 rev 1.
set -euo pipefail

echo "🔧 Setting up helm scenario 02..."

if ! command -v helm >/dev/null 2>&1; then
  echo "⏳ helm not found; installing..."
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

helm repo add podinfo https://stefanprodan.github.io/podinfo 2>/dev/null || true
helm repo update >/dev/null

# reset previous attempts
helm uninstall web -n upgradens 2>/dev/null || true
kubectl delete namespace upgradens --ignore-not-found 2>/dev/null || true

helm install web podinfo/podinfo \
  --version 6.5.4 \
  -n upgradens --create-namespace \
  --set replicaCount=2 \
  --wait --timeout 3m

# prove the baseline: revision 1, chart 6.5.4
REV=$(helm list -n upgradens -f '^web$' -o json | grep -o '"revision":"[^"]*"' | cut -d'"' -f4)
CHART=$(helm list -n upgradens -f '^web$' -o json | grep -o '"chart":"[^"]*"' | cut -d'"' -f4)
if [ "$REV" != "1" ] || [ "$CHART" != "podinfo-6.5.4" ]; then
  echo "❌ ERROR: baseline wrong (rev=$REV chart=$CHART)"
  exit 1
fi

echo ""
helm list -n upgradens
echo ""
echo "✅ Environment ready (release web at 6.5.4, revision 1). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying helm scenario 02 ==="

HIST=$(helm history web -n upgradens --max 10 2>/dev/null)

echo "$HIST" | grep -q "podinfo-6.6.0" \
  && ok "history shows the 6.6.0 upgrade happened" \
  || bad "no 6.6.0 revision in history; step 1 was skipped"

CHART=$(helm list -n upgradens -f '^web$' -o json 2>/dev/null | grep -o '"chart":"[^"]*"' | cut -d'"' -f4)
check "current chart rolled back to podinfo-6.5.4" "$CHART" "podinfo-6.5.4"

STATUS=$(helm list -n upgradens -f '^web$' -o json 2>/dev/null | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
check "release status deployed" "$STATUS" "deployed"

REV=$(helm list -n upgradens -f '^web$' -o json 2>/dev/null | grep -o '"revision":"[^"]*"' | cut -d'"' -f4)
check "current revision is 3 (install, upgrade, rollback)" "$REV" "3"

VAL=$(helm get values web -n upgradens 2>/dev/null | grep replicaCount | awk '{print $2}')
check "replicaCount override survived the round trip" "$VAL" "2"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup
set -u
echo "🧹 Cleaning up helm scenario 02..."
helm uninstall web -n upgradens 2>/dev/null || true
kubectl delete namespace upgradens --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
