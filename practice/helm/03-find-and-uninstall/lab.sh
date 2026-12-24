#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# helm/03-find-and-uninstall - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 03 setup: hides release "legacy" in a namespace the
# student must discover, plus a "keep-me" release that must survive.
set -euo pipefail

echo "🔧 Setting up helm scenario 03..."

if ! command -v helm >/dev/null 2>&1; then
  echo "⏳ helm not found; installing..."
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

helm repo add podinfo https://stefanprodan.github.io/podinfo 2>/dev/null || true
helm repo update >/dev/null

# reset previous attempts
helm uninstall legacy -n ops-archive 2>/dev/null || true
helm uninstall keep-me -n prod-tools 2>/dev/null || true
kubectl delete namespace ops-archive prod-tools --ignore-not-found 2>/dev/null || true
rm -f /root/release-ns.txt

helm install legacy podinfo/podinfo --version 6.5.4 \
  -n ops-archive --create-namespace --wait --timeout 3m
helm install keep-me podinfo/podinfo --version 6.5.4 \
  -n prod-tools --create-namespace --wait --timeout 3m

# record keep-me's revision so verify can prove it was untouched
helm list -n prod-tools -f '^keep-me$' -o json | grep -o '"revision":"[^"]*"' | cut -d'"' -f4 \
  > /tmp/.keepme-revision

# prove the situation: both releases deployed
for PAIR in "legacy ops-archive" "keep-me prod-tools"; do
  R=${PAIR% *}; N=${PAIR#* }
  S=$(helm list -n "$N" -f "^$R\$" -o json | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
  if [ "$S" != "deployed" ]; then
    echo "❌ ERROR: release $R in $N is '$S', expected deployed."
    exit 1
  fi
done

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying helm scenario 03 ==="

if [ -f /root/release-ns.txt ]; then
  NS=$(tr -d '[:space:]' < /root/release-ns.txt)
  check "release-ns.txt names the right namespace" "$NS" "ops-archive"
else
  bad "/root/release-ns.txt missing"
fi

if helm list -A 2>/dev/null | awk '{print $1}' | grep -qx legacy; then
  bad "release legacy still exists somewhere"
else
  ok "release legacy removed from the cluster"
fi

STATUS=$(helm list -n prod-tools -f '^keep-me$' -o json 2>/dev/null | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
check "keep-me still deployed" "$STATUS" "deployed"

REV=$(helm list -n prod-tools -f '^keep-me$' -o json 2>/dev/null | grep -o '"revision":"[^"]*"' | cut -d'"' -f4)
WANT=$(cat /tmp/.keepme-revision 2>/dev/null)
check "keep-me revision untouched" "$REV" "${WANT:-1}"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup
set -u
echo "🧹 Cleaning up helm scenario 03..."
helm uninstall legacy -n ops-archive 2>/dev/null || true
helm uninstall keep-me -n prod-tools 2>/dev/null || true
kubectl delete namespace ops-archive prod-tools --ignore-not-found 2>/dev/null || true
rm -f /root/release-ns.txt /tmp/.keepme-revision
echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
