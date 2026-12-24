#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q15-events-crictl - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q15: event forensics..."

NODES=$(kubectl get nodes --no-headers | wc -l | tr -d ' ')
if [ "$NODES" -lt 2 ]; then
  echo "❌ ERROR: this question needs the 2-node playground ($NODES node found)."
  exit 1
fi

kubectl delete deploy event-dummy --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/15
rm -f /opt/course/15/events.sh /opt/course/15/pod-kill.log \
      /opt/course/15/container-kill.log /opt/course/15/finding.txt

kubectl create deployment event-dummy --image=nginx:1-alpine --replicas=1
kubectl rollout status deploy/event-dummy --timeout=120s

# it must run on node01 (controlplane is tainted on kubeadm playgrounds)
NODE=$(kubectl get pod -l app=event-dummy -o jsonpath='{.items[0].spec.nodeName}')
if [ "$NODE" != "node01" ]; then
  echo "⚠️  event-dummy runs on $NODE (expected node01); crictl steps must happen there."
fi

touch /tmp/.mockb-q15-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q15 ==="

F=/opt/course/15/events.sh
if [ -s "$F" ] && grep -q 'sort-by' "$F" && grep -q 'creationTimestamp' "$F"; then
  sh "$F" >/dev/null 2>&1 && ok "events.sh runs and sorts by creationTimestamp" \
    || bad "events.sh exists but fails to execute"
else
  bad "events.sh missing or lacks --sort-by=.metadata.creationTimestamp"
fi

if [ -s /opt/course/15/pod-kill.log ] \
   && grep -q 'Killing' /opt/course/15/pod-kill.log \
   && grep -q 'Scheduled' /opt/course/15/pod-kill.log; then
  ok "pod-kill.log shows Killing plus Scheduled (new pod created)"
else
  bad "pod-kill.log missing Killing/Scheduled events of the pod replacement"
fi

if [ -s /opt/course/15/container-kill.log ] \
   && grep -Eq 'Started|Created|Pulled' /opt/course/15/container-kill.log; then
  ok "container-kill.log shows the kubelet restart events"
else
  bad "container-kill.log missing the kubelet restart events"
fi

# restart counter is the physical proof of the in-place restart
RESTARTS=$(kubectl get pod -l app=event-dummy -o jsonpath='{.items[0].status.containerStatuses[0].restartCount}' 2>/dev/null)
[ "${RESTARTS:-0}" -ge 1 ] && ok "pod restartCount >= 1 after the crictl kill ($RESTARTS)" \
                           || bad "pod restartCount is '${RESTARTS:-0}'; the container was never killed in place"

[ -s /opt/course/15/finding.txt ] && ok "finding.txt written" || bad "finding.txt missing"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q15..."
kubectl delete deploy event-dummy --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/15 || true
rm -f /tmp/.mockb-q15-setup || true
echo "✅ Q15 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
