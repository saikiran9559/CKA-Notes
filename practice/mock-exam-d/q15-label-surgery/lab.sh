#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q15-label-surgery - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q15: label surgery..."

kubectl create namespace project-meta --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pods --all -n project-meta --force --grace-period=0 2>/dev/null || true
mkdir -p /opt/course/15
rm -f /opt/course/15/selected.txt

mkpod(){ # name labels-json
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: ${1}
  namespace: project-meta
  labels: ${2}
spec:
  containers:
  - name: main
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
EOF
}
mkpod fe-1   '{tier: frontend}'
mkpod fe-2   '{tier: frontend}'
mkpod be-1   '{tier: backend}'
mkpod be-2   '{tier: backend}'
mkpod db-1   '{tier: db}'
mkpod misc-1 '{tier: deprecated}'

kubectl wait --for=condition=Ready pod --all -n project-meta --timeout=120s

touch /tmp/.mockd-q15-setup
echo ""
kubectl get pods -n project-meta --show-labels
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q15 ==="

for P in fe-1 fe-2; do
  check "$P env=prod" "$(jp pod $P -n project-meta -o jsonpath='{.metadata.labels.env}')" "prod"
done

T=$(jp pod misc-1 -n project-meta -o jsonpath='{.metadata.labels.tier}')
[ -z "$T" ] && ok "misc-1 tier label removed" || bad "misc-1 still labeled tier=$T"

check "be-1 annotation owner" "$(jp pod be-1 -n project-meta -o jsonpath='{.metadata.annotations.owner}')" "team-blue"

WANT=$(printf "be-1\nbe-2")
GOT=$(sed 's|^pod/||' /opt/course/15/selected.txt 2>/dev/null | sed '/^$/d' | sort)
check "selected.txt holds exactly be-1 and be-2" "$GOT" "$WANT"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q15..."
kubectl delete namespace project-meta --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/15 || true
rm -f /tmp/.mockd-q15-setup || true
echo "✅ Q15 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
