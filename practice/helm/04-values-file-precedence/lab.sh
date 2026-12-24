#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# helm/04-values-file-precedence - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 04 setup: helm present, podinfo repo registered (repos are
# scenario 01's lesson, not this one), previous attempts wiped.
set -euo pipefail

echo "🔧 Setting up helm scenario 04..."

if ! command -v helm >/dev/null 2>&1; then
  echo "⏳ helm not found; installing..."
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi
helm version --short

# reset previous attempts
helm uninstall shop -n valuesns 2>/dev/null || true
kubectl delete namespace valuesns --ignore-not-found 2>/dev/null || true
rm -f /root/web-values.yaml /root/user-values.yaml /root/all-values.yaml

# this scenario starts WITH the repo in place
helm repo add podinfo https://stefanprodan.github.io/podinfo 2>/dev/null || true
helm repo update >/dev/null

# prove the starting state
helm search repo podinfo/podinfo --version 6.5.4 | grep -q 6.5.4 \
  || { echo "❌ ERROR: chart 6.5.4 not searchable; repo setup failed."; exit 1; }
if helm list -n valuesns 2>/dev/null | grep -q shop; then
  echo "❌ ERROR: release shop still present; reset failed."; exit 1
fi

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying helm scenario 04 ==="

# the ticket's values file: 3 replicas + the message
grep -Eq '^replicaCount:[[:space:]]*3' /root/web-values.yaml 2>/dev/null \
  && ok "web-values.yaml dictates replicaCount 3" \
  || bad "web-values.yaml missing or replicaCount not 3"
grep -q 'cka practice' /root/web-values.yaml 2>/dev/null \
  && ok "web-values.yaml carries the ui message" \
  || bad "web-values.yaml missing the ui message"

STATUS=$(helm list -n valuesns -f '^shop$' -o json 2>/dev/null | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
check "release shop deployed in valuesns" "$STATUS" "deployed"
CHART=$(helm list -n valuesns -f '^shop$' -o json 2>/dev/null | grep -o '"chart":"[^"]*"' | cut -d'"' -f4)
check "chart version podinfo-6.5.4" "$CHART" "podinfo-6.5.4"

# --set must have beaten the file: 2 replicas, recorded in helm values
REPLICAS=$(kubectl get deploy shop-podinfo -n valuesns -o jsonpath='{.spec.replicas}' 2>/dev/null)
check "deployment runs 2 replicas (--set beat the file)" "$REPLICAS" "2"
HV=$(helm get values shop -n valuesns -o yaml 2>/dev/null | grep -E '^replicaCount:' | awk '{print $2}')
check "helm user values record replicaCount 2" "$HV" "2"

# the file was really passed: its OTHER key is live in the pod spec
MSG=$(kubectl get deploy shop-podinfo -n valuesns \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="PODINFO_UI_MESSAGE")].value}' 2>/dev/null)
check "ui.message from the file is live in the deployment" "$MSG" "cka practice"

# user-supplied dump: your keys yes, chart defaults no
if grep -Eq '^replicaCount:[[:space:]]*2' /root/user-values.yaml 2>/dev/null \
   && grep -q 'cka practice' /root/user-values.yaml 2>/dev/null; then
  ok "user-values.yaml holds the supplied values"
else
  bad "user-values.yaml missing supplied values (helm get values)"
fi
grep -q 'repository:' /root/user-values.yaml 2>/dev/null \
  && bad "user-values.yaml contains chart defaults; that is --all output" \
  || ok "user-values.yaml free of chart defaults"

# computed dump: defaults must be present
grep -q 'repository: ghcr.io/stefanprodan/podinfo' /root/all-values.yaml 2>/dev/null \
  && ok "all-values.yaml holds the computed values (defaults included)" \
  || bad "all-values.yaml missing chart defaults (use helm get values --all)"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup
set -u
echo "🧹 Cleaning up helm scenario 04..."
helm uninstall shop -n valuesns 2>/dev/null || true
kubectl delete namespace valuesns --ignore-not-found 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true
rm -f /root/web-values.yaml /root/user-values.yaml /root/all-values.yaml
echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
