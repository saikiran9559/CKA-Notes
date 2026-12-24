#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q09-priorityclass - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q9: PriorityClass..."

kubectl create namespace project-power --dry-run=client -o yaml | kubectl apply -f -
kubectl delete pc power-critical --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/9
rm -f /opt/course/9/current-highest.txt

kubectl apply -f - <<'EOF'
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: batch-low
value: 5000
globalDefault: false
description: "Batch jobs, safe to preempt."
---
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: service-standard
value: 20000
globalDefault: false
description: "Standard long-running services."
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: project-power
spec:
  replicas: 2
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
      - name: api
        image: nginx:1-alpine
        resources:
          requests: {cpu: 10m, memory: 20Mi}
EOF

kubectl rollout status -n project-power deploy/api --timeout=120s

touch /tmp/.mockb-q09-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q9 ==="

# compute the expected highest non-system class dynamically,
# excluding the student's own new class
HIGH=$(kubectl get pc -o jsonpath='{range .items[*]}{.metadata.name} {.value}{"\n"}{end}' 2>/dev/null \
  | grep -v '^system-' | grep -v '^power-critical ' | sort -k2 -n | tail -1)
HNAME=$(echo "$HIGH" | awk '{print $1}')
HVAL=$(echo "$HIGH" | awk '{print $2}')

GOT=$(tr -s ' \t' ' ' < /opt/course/9/current-highest.txt 2>/dev/null | sed 's/^ *//;s/ *$//' | head -1)
check "current-highest.txt" "$GOT" "$HNAME $HVAL"

WANT=$((HVAL + 1000))
check "power-critical value" "$(jp pc power-critical -o jsonpath='{.value}')" "$WANT"
GD=$(jp pc power-critical -o jsonpath='{.globalDefault}')
[ "$GD" != "true" ] && ok "power-critical is not the global default" \
                    || bad "power-critical must not be globalDefault"
jp pc power-critical -o jsonpath='{.description}' | grep -q 'project-power' \
  && ok "description mentions project-power" \
  || bad "description does not mention project-power"

check "deployment uses the class" \
  "$(jp deploy api -n project-power -o jsonpath='{.spec.template.spec.priorityClassName}')" "power-critical"
check "2 ready replicas" "$(jp deploy api -n project-power -o jsonpath='{.status.readyReplicas}')" "2"

PRIOS=$(kubectl get pods -n project-power -l app=api \
  -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.spec.priority}{"\n"}{end}' 2>/dev/null | sort -u)
check "running pods carry priority $WANT" "$PRIOS" "$WANT"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q9..."
kubectl delete namespace project-power --ignore-not-found 2>/dev/null || true
kubectl delete pc power-critical batch-low service-standard --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/9 || true
rm -f /tmp/.mockb-q09-setup || true
echo "✅ Q9 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
