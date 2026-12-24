#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# cluster-networking/03-pod-dns-policy - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 03 setup: a healthy control pod and a legacy pod whose
# dnsPolicy: Default cuts it off from cluster DNS.
set -euo pipefail

echo "🔧 Setting up cluster-networking scenario 03..."

kubectl delete namespace dnspol --ignore-not-found 2>/dev/null || true
while kubectl get ns dnspol >/dev/null 2>&1; do sleep 2; done
kubectl create namespace dnspol

kubectl create deployment db --image=nginx:1.27 -n dnspol
kubectl expose deployment db --port=80 -n dnspol
kubectl run control -n dnspol --image=busybox:1.36 --command -- sleep 3600

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: legacy-app
  namespace: dnspol
spec:
  dnsPolicy: Default          # FAULT: inherit the NODE's resolv.conf
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
EOF

kubectl rollout status deploy/db -n dnspol --timeout=120s
kubectl wait --for=condition=Ready pod/control pod/legacy-app -n dnspol --timeout=120s

# prove the asymmetry: control resolves, legacy does not (retried;
# one early lookup after pod-Ready can time out harmlessly)
CTRL_OK=no
for i in 1 2 3 4; do
  if kubectl exec control -n dnspol -- nslookup -timeout=5 db.dnspol.svc.cluster.local >/dev/null 2>&1; then
    CTRL_OK=yes; break
  fi
  sleep 5
done
if [ "$CTRL_OK" != "yes" ]; then
  echo "❌ ERROR: control pod cannot resolve db; cluster DNS broken, not the drill's fault."
  echo "   Triage: k get deploy coredns -n kube-system; k rollout restart deploy/coredns -n kube-system"
  exit 1
fi
if kubectl exec legacy-app -n dnspol -- nslookup -timeout=3 db.dnspol.svc.cluster.local >/dev/null 2>&1; then
  echo "❌ ERROR: legacy-app resolves cluster names; fault did not land."
  exit 1
fi

echo ""
echo "✅ Environment ready (fault confirmed). Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying cluster-networking scenario 03 ==="

check "pod legacy-app Running" "$(kubectl get po legacy-app -n dnspol -o jsonpath='{.status.phase}' 2>/dev/null)" "Running"
check "image still busybox:1.36" "$(kubectl get po legacy-app -n dnspol -o jsonpath='{.spec.containers[0].image}' 2>/dev/null)" "busybox:1.36"
check "dnsPolicy is ClusterFirst" "$(kubectl get po legacy-app -n dnspol -o jsonpath='{.spec.dnsPolicy}' 2>/dev/null)" "ClusterFirst"

kubectl exec legacy-app -n dnspol -- nslookup -timeout=5 db.dnspol.svc.cluster.local >/dev/null 2>&1 \
  && ok "legacy-app resolves db.dnspol.svc.cluster.local" || bad "legacy-app still cannot resolve db.dnspol.svc.cluster.local"
kubectl exec legacy-app -n dnspol -- nslookup -timeout=5 kubernetes.default.svc.cluster.local >/dev/null 2>&1 \
  && ok "legacy-app resolves kubernetes.default.svc.cluster.local" || bad "legacy-app cannot resolve kubernetes.default.svc.cluster.local"

# no /etc/hosts cheating
if kubectl get po legacy-app -n dnspol -o jsonpath='{.spec.hostAliases}' 2>/dev/null | grep -q .; then
  bad "hostAliases present: the task asked for the DNS policy fix"
else
  ok "no hostAliases shortcut"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup
set -u
echo "🧹 Cleaning up cluster-networking scenario 03..."
kubectl delete namespace dnspol --ignore-not-found 2>/dev/null || true
echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
