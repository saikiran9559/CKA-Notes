#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-c/q16-clusterrole-forbidden - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q16: forbidden operator..."

kubectl create namespace project-radar --dry-run=client -o yaml | kubectl apply -f -
kubectl delete clusterrolebinding radar-node-reader --ignore-not-found 2>/dev/null || true
kubectl delete clusterrole node-reader --ignore-not-found 2>/dev/null || true
kubectl delete deploy radar -n project-radar --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/16
rm -f /opt/course/16/can-i.txt

# the "operator": reproduces the real apiserver denial in its logs.
# (busybox has no kubectl; the message matches what the API returns.)
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: radar
  namespace: project-radar
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: radar
  namespace: project-radar
spec:
  replicas: 1
  selector:
    matchLabels: {app: radar}
  template:
    metadata:
      labels: {app: radar}
    spec:
      serviceAccountName: radar
      containers:
      - name: radar
        image: busybox:1.36
        command:
        - sh
        - -c
        - |
          while true; do
            echo "$(date) ERROR syncing node inventory: nodes is forbidden: User \"system:serviceaccount:project-radar:radar\" cannot list resource \"nodes\" in API group \"\" at the cluster scope"
            sleep 20
          done
EOF

kubectl rollout status -n project-radar deploy/radar --timeout=120s

# prove the planted state: the SA really lacks the permission
if [ "$(kubectl auth can-i list nodes --as=system:serviceaccount:project-radar:radar 2>/dev/null)" = "yes" ]; then
  echo "❌ ERROR: SA can already list nodes; rerun setup after cleanup."
  exit 1
fi

touch /tmp/.mockc-q16-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q16 ==="

RES=$(jp clusterrole node-reader -o jsonpath='{.rules[*].resources[*]}')
check "ClusterRole resources: nodes only" "$RES" "nodes"
VERBS=$(jp clusterrole node-reader -o jsonpath='{.rules[*].verbs[*]}' | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')
check "ClusterRole verbs get/list/watch" "$VERBS" "get list watch"

check "CRB roleRef" "$(jp clusterrolebinding radar-node-reader -o jsonpath='{.roleRef.kind}/{.roleRef.name}')" "ClusterRole/node-reader"
check "CRB subject" "$(jp clusterrolebinding radar-node-reader -o jsonpath='{.subjects[0].kind}/{.subjects[0].namespace}/{.subjects[0].name}')" "ServiceAccount/project-radar/radar"

AS="system:serviceaccount:project-radar:radar"
[ "$(kubectl auth can-i list nodes --as=$AS 2>/dev/null)" = "yes" ] \
  && ok "SA can list nodes" || bad "SA still cannot list nodes"
[ "$(kubectl auth can-i delete nodes --as=$AS 2>/dev/null)" = "no" ] \
  && ok "SA cannot delete nodes (least privilege)" || bad "SA can delete nodes; verbs too wide"
[ "$(kubectl auth can-i get secrets -A --as=$AS 2>/dev/null)" = "no" ] \
  && ok "SA cannot read secrets (least privilege)" || bad "SA can read secrets; over-granted (cluster-admin?)"

GOT=$(tr -d '[:space:]' < /opt/course/16/can-i.txt 2>/dev/null)
check "can-i.txt says yes" "$GOT" "yes"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q16..."
kubectl delete clusterrolebinding radar-node-reader --ignore-not-found 2>/dev/null || true
kubectl delete clusterrole node-reader --ignore-not-found 2>/dev/null || true
kubectl delete namespace project-radar --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/16 || true
rm -f /tmp/.mockc-q16-setup || true
echo "✅ Q16 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
