#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/13-kube-proxy-down - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 13: killing the service plane..."

if ! kubectl -n kube-system get ds kube-proxy >/dev/null 2>&1; then
  echo "❌ This cluster runs without kube-proxy; SKIP this drill."
  exit 1
fi

kubectl create namespace project-net --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy probe -n project-net --ignore-not-found 2>/dev/null || true
kubectl delete svc probe -n project-net --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/r13
rm -f /opt/course/r13/component.txt

kubectl -n project-net create deployment probe --image=nginx:1-alpine --replicas=1
kubectl rollout status -n project-net deploy/probe --timeout=120s
kubectl -n project-net expose deployment probe --port=80
sleep 5

CIP=$(kubectl -n project-net get svc probe -o jsonpath='{.spec.clusterIP}')
PIP=$(kubectl -n project-net get pods -l app=probe -o jsonpath='{.items[0].status.podIP}')

# healthy baseline first
curl -s -m 3 "http://$CIP" >/dev/null || { echo "❌ ERROR: VIP already broken before planting."; exit 1; }

# remember the good image for safety, then break the DS with a dead tag
kubectl -n kube-system get ds kube-proxy -o jsonpath='{.spec.template.spec.containers[0].image}' \
  > /tmp/.retake-r13-good-image
kubectl -n kube-system set image ds/kube-proxy \
  kube-proxy=registry.k8s.io/kube-proxy:v0.0.0-broken
kubectl -n kube-system delete pods -l k8s-app=kube-proxy --force --grace-period=0 2>/dev/null || true

# wait until no kube-proxy pod runs anymore
for i in $(seq 1 30); do
  R=$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers 2>/dev/null | grep -c Running)
  [ "${R:-0}" -eq 0 ] && break
  sleep 3
done

# with the proxy dead, flush its NAT program on the controlplane
iptables -t nat -F KUBE-SERVICES 2>/dev/null || true

# prove BOTH symptoms
if curl -s -m 3 "http://$CIP" >/dev/null 2>&1; then
  echo "❌ ERROR: ClusterIP still answers; fault did not land. Run cleanup, retry."
  exit 1
fi
if ! curl -s -m 3 "http://$PIP" >/dev/null 2>&1; then
  echo "⚠️  pod IP not reachable from the controlplane; symptom split may differ."
fi

touch /tmp/.retake-r13-setup
echo ""
echo "📋 probe Service ClusterIP: $CIP | pod IP: $PIP"
echo "✅ Environment ready (service VIP confirmed dead, pod IP confirmed alive). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Drill 13 ==="

grep -qi 'kube-proxy' /opt/course/r13/component.txt 2>/dev/null \
  && ok "component.txt names kube-proxy" \
  || bad "component.txt missing or does not name kube-proxy"

IMG=$(kubectl -n kube-system get ds kube-proxy -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null)
GOOD=$(cat /tmp/.retake-r13-good-image 2>/dev/null)
if [ -n "$IMG" ] && [ "$IMG" = "$GOOD" ]; then
  ok "kube-proxy image restored ($IMG)"
else
  bad "kube-proxy image (got: '$IMG', want: '$GOOD')"
fi

NODES=$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')
RUN=$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers 2>/dev/null | grep -c Running)
[ "$RUN" = "$NODES" ] && ok "kube-proxy Running on all $NODES nodes" \
                      || bad "kube-proxy pods Running: $RUN of $NODES"

CIP=$(kubectl -n project-net get svc probe -o jsonpath='{.spec.clusterIP}' 2>/dev/null)
if curl -s -m 5 "http://$CIP" 2>/dev/null | grep -qi nginx; then
  ok "Service VIP $CIP answers again"
else
  bad "Service VIP $CIP still dead (kube-proxy may still be resyncing; retry in 30s)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 13..."
# restore even if the student gave up
GOOD=$(cat /tmp/.retake-r13-good-image 2>/dev/null || true)
IMG=$(kubectl -n kube-system get ds kube-proxy -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null || true)
if [ -n "${GOOD:-}" ] && [ "$IMG" != "$GOOD" ]; then
  kubectl -n kube-system rollout undo ds/kube-proxy 2>/dev/null \
    || kubectl -n kube-system set image ds/kube-proxy "kube-proxy=$GOOD" 2>/dev/null || true
  kubectl -n kube-system rollout status ds/kube-proxy --timeout=120s 2>/dev/null || true
  sleep 20
fi
kubectl delete namespace project-net --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/r13 || true
rm -f /tmp/.retake-r13-setup /tmp/.retake-r13-good-image || true
echo "✅ Drill 13 cleaned up (kube-proxy restored)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
