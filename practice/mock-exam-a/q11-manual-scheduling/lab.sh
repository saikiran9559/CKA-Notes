#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q11-manual-scheduling - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q11: manual scheduling..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

# clean reruns; make sure the scheduler is in place and healthy
[ -f /etc/kubernetes/kube-scheduler.yaml ] && \
  mv /etc/kubernetes/kube-scheduler.yaml /etc/kubernetes/manifests/kube-scheduler.yaml 2>/dev/null || true
kubectl delete pod manual-schedule manual-schedule2 --ignore-not-found --force --grace-period=0 2>/dev/null || true

for i in $(seq 1 30); do
  kubectl -n kube-system get pod 2>/dev/null | grep kube-scheduler | grep -q Running && break
  sleep 2
done
if ! kubectl -n kube-system get pod | grep kube-scheduler | grep -q Running; then
  echo "❌ ERROR: kube-scheduler is not Running; fix the cluster before this question."
  exit 1
fi

touch /tmp/.mock-q11-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q11 ==="

CP=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')

check "manual-schedule Running" "$(jp pod manual-schedule -o jsonpath='{.status.phase}')" "Running"
check "manual-schedule on $CP" "$(jp pod manual-schedule -o jsonpath='{.spec.nodeName}')" "$CP"
check "manual-schedule image" "$(jp pod manual-schedule -o jsonpath='{.spec.containers[0].image}')" "httpd:2-alpine"

# no toleration shortcut: only the two default NoExecute tolerations allowed.
# Running on a tainted controlplane WITHOUT a control-plane toleration is
# only possible if the pod was bound manually; that is the lesson.
TOLS=$(jp pod manual-schedule -o jsonpath='{.spec.tolerations[*].key}')
case "$TOLS" in
  *control-plane*|*master*) bad "manual-schedule carries a control-plane toleration; that is scheduling via toleration, not manual binding" ;;
  *) ok "no control-plane toleration on manual-schedule" ;;
esac

SCHED=$(kubectl -n kube-system get pods 2>/dev/null | grep kube-scheduler | grep -c Running)
check "kube-scheduler Running again" "$SCHED" "1"
[ -f /etc/kubernetes/manifests/kube-scheduler.yaml ] \
  && ok "kube-scheduler manifest back in /etc/kubernetes/manifests/" \
  || bad "kube-scheduler.yaml not in /etc/kubernetes/manifests/"

check "manual-schedule2 Running" "$(jp pod manual-schedule2 -o jsonpath='{.status.phase}')" "Running"
N2=$(jp pod manual-schedule2 -o jsonpath='{.spec.nodeName}')
if [ -n "$N2" ] && [ "$N2" != "$CP" ]; then
  ok "manual-schedule2 scheduled onto worker $N2 by the scheduler"
else
  bad "manual-schedule2 nodeName is '${N2:-<none>}', expected a worker node"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q11..."
[ -f /etc/kubernetes/kube-scheduler.yaml ] && \
  mv /etc/kubernetes/kube-scheduler.yaml /etc/kubernetes/manifests/kube-scheduler.yaml 2>/dev/null || true
kubectl delete pod manual-schedule manual-schedule2 --ignore-not-found --force --grace-period=0 2>/dev/null || true
rm -f /tmp/.mock-q11-setup || true
echo "✅ Q11 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
