#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-d/q17-broken-pod-hunt - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q17: broken pod hunt..."

for NS in hunt-a hunt-b hunt-c; do
  kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
done
kubectl delete pod crash-1 -n hunt-a --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pod image-1 -n hunt-b --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete job broken-job -n hunt-c --ignore-not-found 2>/dev/null || true
kubectl delete deploy healthy-app -n hunt-b --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/17
rm -f /opt/course/17/broken.txt

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: crash-1
  namespace: hunt-a
spec:
  containers:
  - name: main
    image: busybox:1.36
    command: ["sh", "-c", "echo boom >&2; exit 1"]
---
apiVersion: v1
kind: Pod
metadata:
  name: image-1
  namespace: hunt-b
spec:
  containers:
  - name: main
    image: nginx:1-alpine-not-a-real-tag-d17
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: healthy-app
  namespace: hunt-b
spec:
  replicas: 1
  selector:
    matchLabels: {app: healthy-app}
  template:
    metadata:
      labels: {app: healthy-app}
    spec:
      containers:
      - name: web
        image: nginx:1-alpine
---
apiVersion: batch/v1
kind: Job
metadata:
  name: broken-job
  namespace: hunt-c
spec:
  backoffLimit: 0
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: task
        image: busybox:1.36
        command: ["sh", "-c", "echo 'job exploded for the postmortem' >&2; exit 2"]
EOF

kubectl rollout status -n hunt-b deploy/healthy-app --timeout=120s

# prove all three faults landed
OKAY=""
for i in $(seq 1 30); do
  A=$(kubectl get pod crash-1 -n hunt-a --no-headers 2>/dev/null | grep -Ec 'CrashLoopBackOff|Error')
  B=$(kubectl get pod image-1 -n hunt-b --no-headers 2>/dev/null | grep -Ec 'ImagePullBackOff|ErrImagePull')
  C=$(kubectl get pods -n hunt-c --no-headers 2>/dev/null | grep -Ec 'Error|Failed')
  if [ "${A:-0}" -ge 1 ] && [ "${B:-0}" -ge 1 ] && [ "${C:-0}" -ge 1 ]; then OKAY=yes; break; fi
  sleep 3
done
if [ -z "$OKAY" ]; then
  echo "❌ ERROR: not all three faults materialized; rerun setup."
  exit 1
fi

JOBPOD=$(kubectl get pods -n hunt-c -l job-name=broken-job -o jsonpath='{.items[0].metadata.name}')
echo "$JOBPOD" > /tmp/.mockd-q17-jobpod

touch /tmp/.mockd-q17-setup
echo ""
echo "✅ Environment ready (3 broken pods planted). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q17 ==="

JOBPOD=$(cat /tmp/.mockd-q17-jobpod 2>/dev/null)
F=/opt/course/17/broken.txt
if [ -s "$F" ]; then
  N=$(sed '/^$/d' "$F" | wc -l | tr -d ' ')
  [ "$N" = "3" ] && ok "broken.txt lists 3 pods" || bad "broken.txt has $N lines, expected 3"
  grep -q 'hunt-a/crash-1' "$F" && ok "crash-1 listed" || bad "hunt-a/crash-1 missing from the list"
  grep -q 'hunt-b/image-1' "$F" && ok "image-1 listed" || bad "hunt-b/image-1 missing from the list"
  grep -q "hunt-c/${JOBPOD}" "$F" && ok "job pod listed" || bad "hunt-c/${JOBPOD} missing from the list"
  grep -q 'healthy-app' "$F" && bad "a HEALTHY pod ended up on the broken list" || ok "no healthy pods listed"
else
  bad "broken.txt missing or empty"
fi

kubectl get pod crash-1 -n hunt-a >/dev/null 2>&1 \
  && bad "standalone pod crash-1 still exists" || ok "crash-1 deleted"
kubectl get pod image-1 -n hunt-b >/dev/null 2>&1 \
  && bad "standalone pod image-1 still exists" || ok "image-1 deleted"

kubectl get pod "$JOBPOD" -n hunt-c >/dev/null 2>&1 \
  && ok "job pod kept for the postmortem" || bad "the Job's pod was deleted; evidence destroyed"
kubectl get job broken-job -n hunt-c >/dev/null 2>&1 \
  && ok "Job broken-job kept" || bad "Job broken-job was deleted"

R=$(kubectl get deploy healthy-app -n hunt-b -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
[ "$R" = "1" ] && ok "healthy workload untouched" || bad "healthy-app damaged (ready: '${R:-none}')"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q17..."
kubectl delete namespace hunt-a hunt-b hunt-c --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/17 || true
rm -f /tmp/.mockd-q17-setup /tmp/.mockd-q17-jobpod || true
echo "✅ Q17 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
