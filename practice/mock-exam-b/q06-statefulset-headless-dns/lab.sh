#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q06-statefulset-headless-dns - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q6: StatefulSet without its headless Service..."

kubectl create namespace project-mars --dry-run=client -o yaml | kubectl apply -f -
kubectl delete sts db -n project-mars --ignore-not-found 2>/dev/null || true
kubectl delete svc db -n project-mars --ignore-not-found 2>/dev/null || true

# the API does not validate serviceName, so this comes up healthy
# while per-pod DNS silently does not exist
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: db
  namespace: project-mars
spec:
  serviceName: db
  replicas: 2
  selector:
    matchLabels: {app: db}
  template:
    metadata:
      labels: {app: db}
    spec:
      containers:
      - name: db
        image: nginx:1-alpine
        ports:
        - containerPort: 80
EOF

kubectl rollout status -n project-mars sts/db --timeout=120s

# record UID so verify can prove the sts was not recreated
kubectl get sts db -n project-mars -o jsonpath='{.metadata.uid}' > /tmp/.mockb-q06-uid

# prove the fault: per-pod FQDN must NOT resolve yet
if kubectl run q6-dnscheck --image=busybox:1.36 --restart=Never --rm -i --quiet \
    --command -- nslookup db-0.db.project-mars.svc.cluster.local 2>/dev/null | grep -q 'Address: 10\.'; then
  echo "❌ ERROR: per-pod DNS already resolves; fault did not plant. Rerun setup."
  exit 1
fi

touch /tmp/.mockb-q06-setup
echo ""
echo "✅ Environment ready (DNS lookup confirmed failing). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q6 ==="

check "headless Service db exists (clusterIP None)" \
  "$(jp svc db -n project-mars -o jsonpath='{.spec.clusterIP}')" "None"
SEL=$(jp svc db -n project-mars -o jsonpath='{.spec.selector.app}')
check "service selects the db pods" "$SEL" "db"

check "StatefulSet scaled to 3 ready" "$(jp sts db -n project-mars -o jsonpath='{.status.readyReplicas}')" "3"
check "StatefulSet not recreated (same UID)" \
  "$(jp sts db -n project-mars -o jsonpath='{.metadata.uid}')" "$(cat /tmp/.mockb-q06-uid 2>/dev/null)"

dns(){ kubectl run "q6-v-$RANDOM" --image=busybox:1.36 --restart=Never --rm -i --quiet \
  --command -- nslookup "$1" 2>/dev/null | grep -q 'Address: 10\.'; }

dns db-0.db.project-mars.svc.cluster.local \
  && ok "db-0 per-pod FQDN resolves" || bad "db-0 per-pod FQDN does not resolve"
dns db-2.db.project-mars.svc.cluster.local \
  && ok "db-2 per-pod FQDN resolves" || bad "db-2 per-pod FQDN does not resolve"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q6..."
kubectl delete namespace project-mars --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockb-q06-setup /tmp/.mockb-q06-uid || true
echo "✅ Q6 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
