#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# output-formatting/03-jsonpath-range - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 03 setup: four pods engineered to land in three different
# QoS classes, plus one multi-container pod for the images task.
set -euo pipefail

echo "🔧 Setting up output-formatting scenario 03..."

kubectl delete namespace audit --ignore-not-found 2>/dev/null || true
while kubectl get ns audit >/dev/null 2>&1; do sleep 2; done
kubectl create namespace audit
rm -f /root/qos.txt /root/pod-images.txt /root/burstable.txt

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: alpha
  namespace: audit
spec:
  containers:
  - name: app
    image: nginx:1.27
    resources:                      # requests == limits -> Guaranteed
      requests: {cpu: 100m, memory: 64Mi}
      limits:   {cpu: 100m, memory: 64Mi}
---
apiVersion: v1
kind: Pod
metadata:
  name: beta
  namespace: audit
spec:
  containers:
  - name: app
    image: nginx:1.27
    resources:                      # requests only -> Burstable
      requests: {cpu: 200m}
---
apiVersion: v1
kind: Pod
metadata:
  name: delta
  namespace: audit
spec:
  containers:                       # no resources -> BestEffort
  - name: web
    image: nginx:1.27
  - name: sidecar
    image: busybox:1.36
    command: ["sleep", "3600"]
---
apiVersion: v1
kind: Pod
metadata:
  name: gamma
  namespace: audit
spec:
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]      # no resources -> BestEffort
EOF

# qosClass is set at admission; verify the classes landed as designed
sleep 3
for PAIR in "alpha Guaranteed" "beta Burstable" "delta BestEffort" "gamma BestEffort"; do
  P=${PAIR% *}; WANT=${PAIR#* }
  GOT=$(kubectl get po "$P" -n audit -o jsonpath='{.status.qosClass}')
  if [ "$GOT" != "$WANT" ]; then
    echo "❌ ERROR: pod $P qosClass is '$GOT', expected $WANT"
    exit 1
  fi
done

echo ""
kubectl get po -n audit
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 03 verifier: byte-exact line formats, like killer.sh grades.
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying output-formatting scenario 03 ==="

if [ -f /root/qos.txt ]; then
  WANT=$(printf 'alpha Guaranteed\nbeta Burstable\ndelta BestEffort\ngamma BestEffort')
  GOT=$(sort /root/qos.txt | sed '/^$/d')
  [ "$GOT" = "$WANT" ] && ok "qos.txt exact (name space qosClass per line)" \
    || bad "qos.txt wrong; check the {\" \"} separator and {\"\\n\"} per line"
else bad "/root/qos.txt missing"; fi

if [ -f /root/pod-images.txt ]; then
  LINES=$(sed '/^$/d' /root/pod-images.txt | wc -l | tr -d ' ')
  [ "$LINES" = "4" ] && ok "pod-images.txt has 4 lines" \
    || bad "pod-images.txt has $LINES lines (want 4)"
  grep -qE '^delta: nginx:1.27 busybox:1.36$' /root/pod-images.txt \
    && ok "delta line shows BOTH images, exact format" \
    || bad "delta line wrong (want 'delta: nginx:1.27 busybox:1.36')"
  grep -qE '^alpha: nginx:1.27$' /root/pod-images.txt \
    && ok "alpha line exact" \
    || bad "alpha line wrong (want 'alpha: nginx:1.27')"
else bad "/root/pod-images.txt missing"; fi

if [ -f /root/burstable.txt ]; then
  GOT=$(tr -d '[:space:]' < /root/burstable.txt)
  [ "$GOT" = "beta" ] && ok "burstable.txt names beta (filter worked)" \
    || bad "burstable.txt says '$GOT' (want beta)"
else bad "/root/burstable.txt missing"; fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup
set -u
echo "🧹 Cleaning up output-formatting scenario 03..."
kubectl delete namespace audit --ignore-not-found 2>/dev/null || true
rm -f /root/qos.txt /root/pod-images.txt /root/burstable.txt
echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
