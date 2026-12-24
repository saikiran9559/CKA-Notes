#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q04-native-sidecar - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q4: native sidecar..."

kubectl create namespace project-mercury --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy cleaner -n project-mercury --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cleaner
  namespace: project-mercury
spec:
  replicas: 1
  selector:
    matchLabels: {app: cleaner}
  template:
    metadata:
      labels: {app: cleaner}
    spec:
      containers:
      - name: cleaner
        image: busybox:1.36
        command: ["sh", "-c", "while true; do echo \"$(date) cleaned $((RANDOM % 100)) files\" >> /var/log/cleaner/cleaner.log; sleep 2; done"]
        volumeMounts:
        - name: logs
          mountPath: /var/log/cleaner
      volumes:
      - name: logs
        emptyDir: {}
EOF

kubectl rollout status -n project-mercury deploy/cleaner --timeout=120s

# prove the planted pain: kubectl logs on the main container is empty
POD=$(kubectl get pod -n project-mercury -l app=cleaner -o jsonpath='{.items[0].metadata.name}')
sleep 3
if [ -n "$(kubectl logs -n project-mercury "$POD" 2>/dev/null)" ]; then
  echo "❌ ERROR: main container logs are not empty; scenario did not plant correctly."
  exit 1
fi

touch /tmp/.mockb-q04-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q4 ==="

D="deploy cleaner -n project-mercury"
check "logger initContainer exists" "$(jp $D -o jsonpath='{.spec.template.spec.initContainers[0].name}')" "logger"
check "logger image" "$(jp $D -o jsonpath='{.spec.template.spec.initContainers[0].image}')" "busybox:1.36"
check "sidecar restartPolicy Always" "$(jp $D -o jsonpath='{.spec.template.spec.initContainers[0].restartPolicy}')" "Always"
NC=$(jp $D -o jsonpath='{.spec.template.spec.containers[*].name}' | wc -w | tr -d ' ')
check "still exactly one regular container" "$NC" "1"

M=$(jp $D -o jsonpath='{.spec.template.spec.initContainers[0].volumeMounts[*].mountPath}')
case " $M " in
  *" /var/log/cleaner "*) ok "sidecar mounts the logs volume at /var/log/cleaner" ;;
  *) bad "sidecar mount path (got: '${M:-<none>}')" ;;
esac

check "rollout complete (1 ready)" "$(jp $D -o jsonpath='{.status.readyReplicas}')" "1"

POD=$(kubectl get pod -n project-mercury -l app=cleaner \
  -o jsonpath='{.items[?(@.status.phase=="Running")].metadata.name}' 2>/dev/null | awk '{print $1}')
if [ -n "$POD" ] && kubectl logs -n project-mercury "$POD" -c logger --tail=3 2>/dev/null | grep -q "cleaned"; then
  ok "kubectl logs -c logger streams the cleaner log"
else
  bad "no cleaner log lines via kubectl logs -c logger"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q4..."
kubectl delete namespace project-mercury --ignore-not-found 2>/dev/null || true
rm -f /tmp/.mockb-q04-setup || true
echo "✅ Q4 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
