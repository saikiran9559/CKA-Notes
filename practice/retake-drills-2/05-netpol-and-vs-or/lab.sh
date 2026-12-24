#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills-2/05-netpol-and-vs-or - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

DB_IP_FILE=/tmp/.r2-5-dbip

reach() {  # reach <ns> <pod> -> 0 if the pod gets HTTP from db
  kubectl exec -n "$1" "$2" -- wget -qO- -T 3 "http://$(cat $DB_IP_FILE)" >/dev/null 2>&1
}

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 2-5: three clients, one db..."

for NS in backend frontend intruder; do
  kubectl delete namespace "$NS" --ignore-not-found --wait=true 2>/dev/null || true
done

kubectl create namespace backend
kubectl create namespace frontend
kubectl label namespace frontend tier=frontend --overwrite
kubectl create namespace intruder
kubectl label namespace intruder tier=intruder --overwrite

kubectl run db -n backend --image=nginx:1.27-alpine --labels=app=db --port=80
kubectl run web -n frontend --image=busybox:1.36 --labels=role=client -- sleep 3600
kubectl run other -n frontend --image=busybox:1.36 --labels=role=other -- sleep 3600
kubectl run web -n intruder --image=busybox:1.36 --labels=role=client -- sleep 3600

for P in "backend db" "frontend web" "frontend other" "intruder web"; do
  kubectl wait --for=condition=Ready pod/${P#* } -n ${P%% *} --timeout=120s
done

kubectl get pod db -n backend -o jsonpath='{.status.podIP}' > "$DB_IP_FILE"

# prove the open baseline: all three clients reach db before the policy
for C in "frontend web" "frontend other" "intruder web"; do
  reach ${C%% *} ${C#* } \
    || { echo "❌ ERROR: baseline broken, ${C} cannot reach db pre-policy."; exit 1; }
done

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Drill 2-5 ==="

SEL=$(kubectl get networkpolicy db-allow -n backend -o jsonpath='{.spec.podSelector.matchLabels.app}' 2>/dev/null)
[ "$SEL" = "db" ] && ok "policy db-allow selects app=db" \
  || bad "policy db-allow missing or podSelector not app=db (got: '${SEL:-<none>}')"

# refresh the db IP in case the pod was recreated
kubectl get pod db -n backend -o jsonpath='{.status.podIP}' > "$DB_IP_FILE" 2>/dev/null

reach frontend web \
  && ok "frontend/web (right label, right ns) still reaches db" \
  || bad "frontend/web blocked; the policy is too tight"
reach frontend other \
  && bad "frontend/other reaches db; wrong pod label must be blocked" \
  || ok "frontend/other blocked"
reach intruder web \
  && bad "intruder/web reaches db: your selectors OR together (two list items); the AND form puts both in ONE from item" \
  || ok "intruder/web blocked (the AND held)"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 2-5..."
for NS in backend frontend intruder; do
  kubectl delete namespace "$NS" --ignore-not-found 2>/dev/null || true
done
rm -f "$DB_IP_FILE" || true
echo "✅ Drill 2-5 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
