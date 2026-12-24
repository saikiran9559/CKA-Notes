#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q16-multi-container-pod - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q16: multi-container pod..."

kubectl delete pod multi-container-playground --ignore-not-found --force --grace-period=0 2>/dev/null || true

touch /tmp/.mock-q16-setup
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

P="pod multi-container-playground"
check "pod Running" "$(jp $P -o jsonpath='{.status.phase}')" "Running"

C=$(jp $P -o jsonpath='{range .spec.containers[*]}{.name}={.image} {end}')
case "$C" in *"c1=nginx:1-alpine"*) ok "c1 nginx:1-alpine" ;; *) bad "c1 nginx:1-alpine (got: '$C')" ;; esac
case "$C" in *"c2=busybox:1.36"*)  ok "c2 busybox:1.36"  ;; *) bad "c2 busybox:1.36 (got: '$C')" ;; esac
case "$C" in *"c3=busybox:1.36"*)  ok "c3 busybox:1.36"  ;; *) bad "c3 busybox:1.36 (got: '$C')" ;; esac

VOLS=$(jp $P -o jsonpath='{.spec.volumes[*]}')
echo "$VOLS" | grep -q emptyDir \
  && ok "volume is emptyDir (not persisted, pod-local)" \
  || bad "no emptyDir volume found (got: '$VOLS')"

NM=$(jp $P -o jsonpath='{range .spec.containers[*]}{.volumeMounts[*].mountPath};{end}' | tr ';' '\n' | sed '/^$/d' | wc -l | tr -d ' ')
[ "$NM" -ge 3 ] && ok "volume mounted in all 3 containers" \
               || bad "volume mounted in $NM/3 containers"

NODE=$(jp $P -o jsonpath='{.spec.nodeName}')
ENVVAL=$(kubectl exec multi-container-playground -c c1 -- sh -c 'echo $MY_NODE_NAME' 2>/dev/null)
check "MY_NODE_NAME in c1 equals the pod's node" "$ENVVAL" "$NODE"
# must come from the downward API, not a hardcoded string
FR=$(jp $P -o jsonpath='{.spec.containers[0].env[?(@.name=="MY_NODE_NAME")].valueFrom.fieldRef.fieldPath}')
check "MY_NODE_NAME uses fieldRef spec.nodeName" "$FR" "spec.nodeName"

L1=$(kubectl logs multi-container-playground -c c3 --tail=1 2>/dev/null)
sleep 3
L2=$(kubectl logs multi-container-playground -c c3 --tail=1 2>/dev/null)
if [ -n "$L1" ] && [ "$L1" != "$L2" ]; then
  ok "c3 streams fresh date lines ($L2)"
else
  bad "c3 logs not advancing (last line: '${L2:-<none>}')"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q16..."
kubectl delete pod multi-container-playground --ignore-not-found --force --grace-period=0 2>/dev/null || true
rm -f /tmp/.mock-q16-setup || true
echo "✅ Q16 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
