#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# static-pods/01-wrong-directory - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: a perfectly good manifest in a plausible WRONG
# directory (manifest vs manifests).
set -euo pipefail

echo "🔧 Setting up static-pods scenario 01..."

# reset previous attempts
sudo rm -f /etc/kubernetes/manifests/web-static.yaml /etc/kubernetes/manifest/web-static.yaml
sleep 3

sudo mkdir -p /etc/kubernetes/manifest    # the decoy dir (no trailing s)
sudo tee /etc/kubernetes/manifest/web-static.yaml >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: web-static
  namespace: default
  labels:
    app: web-static
spec:
  containers:
  - name: web
    image: nginx:1.27
    ports:
    - containerPort: 80
EOF

# record the checksum so verify can prove the content was untouched
md5sum /etc/kubernetes/manifest/web-static.yaml | awk '{print $1}' > /tmp/.static01-md5

# prove the fault: pod must NOT exist
sleep 5
if kubectl get po "web-static-$(hostname)" >/dev/null 2>&1; then
  echo "❌ ERROR: pod exists; fault did not land."
  exit 1
fi

echo ""
echo "✅ Environment ready (pod confirmed absent). Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying static-pods scenario 01 ==="
POD="web-static-$(hostname)"

PHASE=$(kubectl get po "$POD" -o jsonpath='{.status.phase}' 2>/dev/null)
[ "$PHASE" = "Running" ] && ok "pod $POD Running" || bad "pod $POD phase '${PHASE:-absent}' (want Running)"

if [ -f /etc/kubernetes/manifests/web-static.yaml ]; then
  ok "manifest in the real staticPodPath"
  GOT=$(md5sum /etc/kubernetes/manifests/web-static.yaml | awk '{print $1}')
  WANT=$(cat /tmp/.static01-md5 2>/dev/null)
  [ "$GOT" = "$WANT" ] && ok "content untouched (checksum matches)" \
    || bad "manifest content changed; the task said move, not edit"
else
  bad "no manifest in /etc/kubernetes/manifests/"
fi

[ -f /etc/kubernetes/manifest/web-static.yaml ] \
  && bad "copy still in the decoy /etc/kubernetes/manifest/" \
  || ok "wrong location cleaned up"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup
set -u
echo "🧹 Cleaning up static-pods scenario 01..."
sudo rm -f /etc/kubernetes/manifests/web-static.yaml /etc/kubernetes/manifest/web-static.yaml
sudo rmdir /etc/kubernetes/manifest 2>/dev/null || true
rm -f /tmp/.static01-md5
echo "✅ Scenario 01 cleaned up (pod disappears in a few seconds)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
