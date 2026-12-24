#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# helm/05-deployed-but-broken - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 05 setup: installs release `payments` with a nonexistent
# image tag (6.5.99). helm install succeeds (it does not wait for
# pods), so `helm list` says deployed while every pod sits in
# ImagePullBackOff. That contradiction IS the scenario.
set -euo pipefail

echo "🔧 Setting up helm scenario 05..."

if ! command -v helm >/dev/null 2>&1; then
  echo "⏳ helm not found; installing..."
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi
helm version --short

# reset previous attempts
helm uninstall payments -n pay-prod 2>/dev/null || true
kubectl delete namespace pay-prod --ignore-not-found 2>/dev/null || true
rm -f /root/releases.txt

helm repo add podinfo https://stefanprodan.github.io/podinfo 2>/dev/null || true
helm repo update >/dev/null

# the broken install: tag 6.5.99 does not exist on ghcr.io
helm install payments podinfo/podinfo --version 6.5.4 \
  -n pay-prod --create-namespace \
  --set image.tag=6.5.99 --set replicaCount=2 >/dev/null

# prove the fault before declaring ready: helm happy, pods not
STATUS=$(helm list -n pay-prod -f '^payments$' -o json 2>/dev/null | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
[ "$STATUS" = "deployed" ] || { echo "❌ ERROR: release not deployed; setup failed."; exit 1; }

echo "⏳ waiting for the symptom (image pull failure) to show..."
BROKEN=0
for _ in $(seq 1 30); do
  BROKEN=$(kubectl get pods -n pay-prod \
    -o jsonpath='{range .items[*]}{.status.containerStatuses[0].state.waiting.reason}{"\n"}{end}' 2>/dev/null \
    | grep -cE 'ErrImagePull|ImagePullBackOff' || true)
  [ "${BROKEN:-0}" -ge 1 ] && break
  sleep 3
done
[ "${BROKEN:-0}" -ge 1 ] || { echo "❌ ERROR: fault did not manifest; no pull failure seen."; exit 1; }

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 05 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying helm scenario 05 ==="

grep -q 'payments' /root/releases.txt 2>/dev/null \
  && ok "releases.txt holds the all-namespaces listing" \
  || bad "releases.txt missing or lacks the payments release (helm list -A)"

# the fix must be recorded in HELM's values, not patched via kubectl
TAG=$(helm get values payments -n pay-prod -o yaml 2>/dev/null | sed -n 's/^[[:space:]]*tag:[[:space:]]*//p' | tr -d '"')
check "helm values carry image tag 6.5.4 (fixed via helm)" "$TAG" "6.5.4"
RC=$(helm get values payments -n pay-prod -o yaml 2>/dev/null | grep -E '^replicaCount:' | awk '{print $2}')
check "replicaCount 2 survived the fix" "$RC" "2"

STATUS=$(helm list -n pay-prod -f '^payments$' -o json 2>/dev/null | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
check "release deployed" "$STATUS" "deployed"
CHART=$(helm list -n pay-prod -f '^payments$' -o json 2>/dev/null | grep -o '"chart":"[^"]*"' | cut -d'"' -f4)
check "chart stayed at podinfo-6.5.4 (no silent version jump)" "$CHART" "podinfo-6.5.4"

# upgrade = revision 2+; uninstall/reinstall would reset to 1
REV=$(helm list -n pay-prod -f '^payments$' -o json 2>/dev/null | grep -o '"revision":"[^"]*"' | cut -d'"' -f4)
[ "${REV:-1}" -ge 2 ] 2>/dev/null \
  && ok "fix landed as a new revision ($REV)" \
  || bad "revision is '${REV:-<none>}'; uninstall/reinstall or no upgrade"

# end state: the running image and readiness
IMG=$(kubectl get deploy payments-podinfo -n pay-prod \
  -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null)
check "deployment runs ghcr.io/stefanprodan/podinfo:6.5.4" "$IMG" "ghcr.io/stefanprodan/podinfo:6.5.4"
READY=$(kubectl get deploy payments-podinfo -n pay-prod -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
check "2 pods Ready" "$READY" "2"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 05 cleanup
set -u
echo "🧹 Cleaning up helm scenario 05..."
helm uninstall payments -n pay-prod 2>/dev/null || true
kubectl delete namespace pay-prod --ignore-not-found 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true
rm -f /root/releases.txt
echo "✅ Scenario 05 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
