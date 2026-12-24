#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q09-networkpolicy-egress - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q9: NetworkPolicy..."

kubectl create namespace project-snake --dry-run=client -o yaml | kubectl apply -f -
kubectl delete networkpolicy np-backend -n project-snake --ignore-not-found 2>/dev/null || true
kubectl delete pod backend-0 db1-0 db2-0 vault-0 -n project-snake \
  --ignore-not-found --force --grace-period=0 2>/dev/null || true

mkpod() {  # name label port
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: ${1}
  namespace: project-snake
  labels: {app: ${2}}
spec:
  containers:
  - name: web
    image: busybox:1.36
    command: ["sh", "-c", "mkdir -p /www && echo ${2} > /www/index.html && httpd -f -p ${3} -h /www"]
EOF
}
mkpod backend-0 backend 4444
mkpod db2-0 db2 2222
mkpod vault-0 vault 3333

# db1 listens on 1111 AND 2222: the second port exposes sloppy
# to/ports pairing in the student's policy (see verify)
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: db1-0
  namespace: project-snake
  labels: {app: db1}
spec:
  containers:
  - name: web
    image: busybox:1.36
    command: ["sh", "-c", "mkdir -p /www && echo db1 > /www/index.html && httpd -p 2222 -h /www && httpd -f -p 1111 -h /www"]
EOF

kubectl wait --for=condition=Ready pod/backend-0 pod/db1-0 pod/db2-0 pod/vault-0 \
  -n project-snake --timeout=120s

DB1=$(kubectl get pod db1-0 -n project-snake -o jsonpath='{.status.podIP}')
DB2=$(kubectl get pod db2-0 -n project-snake -o jsonpath='{.status.podIP}')
VAULT=$(kubectl get pod vault-0 -n project-snake -o jsonpath='{.status.podIP}')

# prove the open starting state: backend reaches ALL three
for T in "$DB1:1111" "$DB2:2222" "$VAULT:3333"; do
  if ! kubectl -n project-snake exec backend-0 -- wget -qO- -T 2 "$T" >/dev/null 2>&1; then
    echo "❌ ERROR: backend-0 cannot reach $T before any policy; CNI issue? Rerun setup."
    exit 1
  fi
done

touch /tmp/.mock-q09-setup
echo ""
kubectl get pods -n project-snake -o wide
echo ""
echo "✅ Environment ready (all connections open). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q9 ==="

if ! kubectl get networkpolicy np-backend -n project-snake >/dev/null 2>&1; then
  bad "NetworkPolicy np-backend not found in project-snake"
else
  ok "NetworkPolicy np-backend exists"
  SEL=$(kubectl get networkpolicy np-backend -n project-snake -o jsonpath='{.spec.podSelector.matchLabels.app}' 2>/dev/null)
  [ "$SEL" = "backend" ] \
    && ok "podSelector app=backend" \
    || bad "podSelector app=backend (got: '${SEL:-<none>}')"
  kubectl get networkpolicy np-backend -n project-snake -o jsonpath='{.spec.policyTypes[*]}' 2>/dev/null | grep -q Egress \
    && ok "policyTypes includes Egress" \
    || bad "policyTypes does not include Egress"
fi

DB1=$(kubectl get pod db1-0 -n project-snake -o jsonpath='{.status.podIP}' 2>/dev/null)
DB2=$(kubectl get pod db2-0 -n project-snake -o jsonpath='{.status.podIP}' 2>/dev/null)
VAULT=$(kubectl get pod vault-0 -n project-snake -o jsonpath='{.status.podIP}' 2>/dev/null)

conn(){ kubectl -n project-snake exec backend-0 -- wget -qO- -T 2 "$1" >/dev/null 2>&1; }

conn "$DB1:1111"  && ok "backend -> db1:1111 still allowed" || bad "backend -> db1:1111 is blocked (too strict)"
conn "$DB2:2222"  && ok "backend -> db2:2222 still allowed" || bad "backend -> db2:2222 is blocked (too strict)"
conn "$VAULT:3333" && bad "backend -> vault:3333 STILL WORKS (policy not effective)" || ok "backend -> vault:3333 blocked"
# cross-port leak check: db1 on the db2 port must not be reachable
conn "$DB1:2222" && bad "backend -> db1:2222 reachable; to/ports pairing too loose" || ok "backend -> db1:2222 blocked (tight pairing)"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q9..."
kubectl delete namespace project-snake --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mock-q09-setup || true
echo "✅ Q9 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
