#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q02-qos-eviction-order - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q2: QoS eviction order..."

kubectl create namespace project-odin --dry-run=client -o yaml | kubectl apply -f -
kubectl delete deploy -n project-odin --all --ignore-not-found >/dev/null 2>&1 || true
mkdir -p /opt/course/2
rm -f /opt/course/2/pods-terminated-first.txt

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: odin-api
  namespace: project-odin
spec:
  replicas: 2
  selector: {matchLabels: {app: odin-api}}
  template:
    metadata: {labels: {app: odin-api}}
    spec:
      containers:
      - name: api
        image: nginx:1-alpine
        resources:
          requests: {cpu: 50m, memory: 20Mi}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: odin-web
  namespace: project-odin
spec:
  replicas: 3
  selector: {matchLabels: {app: odin-web}}
  template:
    metadata: {labels: {app: odin-web}}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
        resources:
          requests: {cpu: 50m, memory: 10Mi}
          limits: {cpu: 100m, memory: 50Mi}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: odin-runner-heavy
  namespace: project-odin
spec:
  replicas: 3
  selector: {matchLabels: {app: odin-runner-heavy}}
  template:
    metadata: {labels: {app: odin-runner-heavy}}
    spec:
      containers:
      - name: runner
        image: nginx:1-alpine
EOF

kubectl rollout status -n project-odin deploy/odin-api --timeout=120s
kubectl rollout status -n project-odin deploy/odin-web --timeout=120s
kubectl rollout status -n project-odin deploy/odin-runner-heavy --timeout=120s

# prove the planted QoS split exists: exactly 3 BestEffort pods
BE=$(kubectl get pods -n project-odin \
  -o jsonpath='{range .items[*]}{.status.qosClass}{"\n"}{end}' | grep -c BestEffort)
if [ "$BE" -ne 3 ]; then
  echo "❌ ERROR: expected 3 BestEffort pods, found $BE. Rerun setup."
  exit 1
fi

touch /tmp/.mock-q02-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q2 ==="

F=/opt/course/2/pods-terminated-first.txt
if [ ! -s "$F" ]; then
  bad "$F missing or empty"
else
  WANT=$(kubectl get pods -n project-odin \
    -o jsonpath='{range .items[*]}{.metadata.name} {.status.qosClass}{"\n"}{end}' \
    | awk '$2=="BestEffort"{print $1}' | sort)
  GOT=$(tr -s ' \t' '\n' < "$F" | sed '/^$/d' | sort)
  if [ "$GOT" = "$WANT" ]; then
    ok "file lists exactly the BestEffort pods"
  else
    bad "file content differs from the BestEffort pod set"
    echo "   want:"; echo "$WANT" | sed 's/^/     /'
    echo "   got:";  echo "$GOT"  | sed 's/^/     /'
  fi
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q2..."
kubectl delete namespace project-odin --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/2 || true
rm -f /tmp/.mock-q02-setup || true
echo "✅ Q2 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
