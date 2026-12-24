#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# troubleshooting/02-broken-scheduler - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 02 setup: corrupts the scheduler's static pod manifest
# (binary name typo), then creates a deployment that cannot schedule.
# A pristine backup goes to /tmp/kube-scheduler.yaml.orig.
set -euo pipefail

MANIFEST=/etc/kubernetes/manifests/kube-scheduler.yaml

echo "🔧 Setting up scenario 02: broken scheduler..."

if [ ! -f "$MANIFEST" ]; then
  echo "❌ ERROR: $MANIFEST not found; run this on the control plane node."
  exit 1
fi

# restore first if a previous run left it broken (idempotent reruns)
if [ -f /tmp/kube-scheduler.yaml.orig ]; then
  sudo cp /tmp/kube-scheduler.yaml.orig "$MANIFEST"
  sleep 10
fi
sudo cp "$MANIFEST" /tmp/kube-scheduler.yaml.orig

kubectl delete deploy sched-test --ignore-not-found 2>/dev/null || true

# FAULT: typo the binary name; the container dies instantly on start
sudo sed -i 's|- kube-scheduler$|- kube-schedulerr|' "$MANIFEST"

echo "⏳ waiting for the kubelet to restart the scheduler (broken)..."
sleep 15

kubectl create deployment sched-test --image=nginx:1.27 --replicas=2

# prove the fault: pods must stay Pending with no scheduler around
sleep 10
PENDING=$(kubectl get po -l app=sched-test --no-headers 2>/dev/null | grep -c Pending || true)
if [ "$PENDING" -lt 2 ]; then
  echo "❌ ERROR: expected 2 Pending pods, got $PENDING; scheduler may still be healthy."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get po -l app=sched-test
kubectl get po -n kube-system | grep scheduler || true
echo ""
echo "✅ Environment ready (fault confirmed). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying scenario 02 ==="

SCHED=$(kubectl get po -n kube-system -l component=kube-scheduler -o jsonpath='{.items[0].status.phase}' 2>/dev/null)
READY=$(kubectl get po -n kube-system -l component=kube-scheduler -o jsonpath='{.items[0].status.containerStatuses[0].ready}' 2>/dev/null)
[ "$SCHED" = "Running" ] && [ "$READY" = "true" ] \
  && ok "kube-scheduler Running and Ready" \
  || bad "kube-scheduler not healthy (phase=$SCHED ready=$READY)"

if sudo grep -q "kube-schedulerr" /etc/kubernetes/manifests/kube-scheduler.yaml 2>/dev/null; then
  bad "manifest still contains the typo'd binary name"
else
  ok "manifest command fixed"
fi

AVAIL=$(kubectl get deploy sched-test -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
[ "$AVAIL" = "2" ] && ok "sched-test 2/2 ready" || bad "sched-test readyReplicas=$AVAIL (want 2)"

PENDING=$(kubectl get po -l app=sched-test --no-headers 2>/dev/null | grep -c Pending || true)
[ "$PENDING" = "0" ] && ok "no Pending pods remain" || bad "$PENDING pod(s) still Pending"

# scheduled BY the scheduler, not by hand: scheduler writes a Scheduled condition
BYPASS=0
for P in $(kubectl get po -l app=sched-test -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  SRC=$(kubectl get po "$P" -o jsonpath='{.status.conditions[?(@.type=="PodScheduled")].status}' 2>/dev/null)
  [ "$SRC" = "True" ] || BYPASS=1
done
[ "$BYPASS" = "0" ] && ok "pods carry PodScheduled=True (scheduler did the placing)" \
                    || bad "a pod lacks PodScheduled condition"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: restores the pristine scheduler manifest.
set -u
echo "🧹 Cleaning up scenario 02..."
if [ -f /tmp/kube-scheduler.yaml.orig ]; then
  sudo cp /tmp/kube-scheduler.yaml.orig /etc/kubernetes/manifests/kube-scheduler.yaml
  rm -f /tmp/kube-scheduler.yaml.orig
  echo "   scheduler manifest restored from backup"
fi
kubectl delete deploy sched-test --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
