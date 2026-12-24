#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q03-pdb-drain-blocked - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q3: PDB-blocked drain..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

kubectl uncordon node01 2>/dev/null || true
kubectl create namespace project-pluto --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pdb --all -n project-pluto --ignore-not-found 2>/dev/null || true
kubectl delete deploy checkout -n project-pluto --ignore-not-found 2>/dev/null || true

# checkout tolerates the controlplane taint so a drain CAN relocate it
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout
  namespace: project-pluto
spec:
  replicas: 3
  selector:
    matchLabels: {app: checkout}
  template:
    metadata:
      labels:
        app: checkout
        tier: frontend
    spec:
      tolerations:
      - key: node-role.kubernetes.io/control-plane
        operator: Exists
        effect: NoSchedule
      containers:
      - name: web
        image: nginx:1-alpine
        resources:
          requests: {cpu: 10m, memory: 20Mi}
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: checkout-guard
  namespace: project-pluto
spec:
  minAvailable: 2
  selector:
    matchLabels: {app: checkout}
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: frontend-guard
  namespace: project-pluto
spec:
  maxUnavailable: 0
  selector:
    matchLabels: {tier: frontend}
EOF

kubectl rollout status -n project-pluto deploy/checkout --timeout=120s

# prove the fault: eviction must be rejected (multiple PDBs match)
POD=$(kubectl get pod -n project-pluto -l app=checkout -o jsonpath='{.items[0].metadata.name}')
ERR=$(kubectl drain node01 --ignore-daemonsets --delete-emptydir-data --timeout=15s 2>&1 || true)
kubectl uncordon node01 >/dev/null 2>&1 || true
if ! echo "$ERR" | grep -qi "too many\|more than one\|multiple"; then
  # some versions phrase it differently; at minimum drain must have failed
  if ! echo "$ERR" | grep -qi "error"; then
    echo "❌ ERROR: drain did not fail as planned; rerun setup."
    exit 1
  fi
fi

touch /tmp/.mockb-q03-setup
echo ""
kubectl get pdb -n project-pluto
echo ""
echo "✅ Environment ready (drain confirmed failing). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q3 ==="

NPDB=$(kubectl get pdb -n project-pluto --no-headers 2>/dev/null | wc -l | tr -d ' ')
check "exactly one PDB left" "$NPDB" "1"
check "it is named checkout-pdb" "$(kubectl get pdb -n project-pluto -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)" "checkout-pdb"
check "minAvailable 2" "$(jp pdb checkout-pdb -n project-pluto -o jsonpath='{.spec.minAvailable}')" "2"
SEL=$(jp pdb checkout-pdb -n project-pluto -o jsonpath='{.spec.selector.matchLabels}')
echo "$SEL" | grep -q 'checkout\|frontend' \
  && ok "PDB selector matches the checkout pods" \
  || bad "PDB selector does not match checkout pods (got: '$SEL')"

UNSCHED=$(jp node node01 -o jsonpath='{.spec.unschedulable}')
check "node01 still cordoned" "$UNSCHED" "true"

ON01=$(kubectl get pods -n project-pluto -l app=checkout \
  -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.spec.nodeName}{"\n"}{end}' 2>/dev/null | grep -c '^node01$')
check "no checkout pod left on node01" "$ON01" "0"
RUN=$(kubectl get pods -n project-pluto -l app=checkout --no-headers 2>/dev/null | grep -c Running)
check "3 checkout replicas Running" "$RUN" "3"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q3..."
kubectl uncordon node01 2>/dev/null || true
kubectl delete namespace project-pluto --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockb-q03-setup || true
echo "✅ Q3 cleaned up (node01 uncordoned)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
