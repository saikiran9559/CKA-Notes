#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# output-formatting/01-dictated-files - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: a small pod zoo with a deterministic oldest pod.
set -euo pipefail

echo "🔧 Setting up output-formatting scenario 01..."

kubectl delete namespace query --ignore-not-found 2>/dev/null || true
# wait out the terminating namespace on reruns
while kubectl get ns query >/dev/null 2>&1; do sleep 2; done
kubectl create namespace query
rm -f /root/web-pods.txt /root/images.txt /root/os.txt /root/oldest.txt

# web-a FIRST and alone, so "oldest" is deterministic even at
# one-second timestamp resolution
kubectl run web-a -n query --image=nginx:1.27 --labels=tier=web
sleep 3

kubectl run web-b -n query --image=nginx:1.27 --labels=tier=web
kubectl run web-c -n query --image=nginx:1.27 --labels=tier=web
kubectl run batch-a -n query --image=busybox:1.36 --labels=tier=batch --command -- sleep 3600
kubectl run batch-b -n query --image=busybox:1.36 --labels=tier=batch --command -- sleep 3600

# existence is enough for the queries; Running not required, but give
# the scheduler a beat so creationTimestamps are all set
sleep 2
N=$(kubectl get po -n query --no-headers | wc -l | tr -d ' ')
if [ "$N" != "5" ]; then
  echo "❌ ERROR: expected 5 pods in query, found $N"
  exit 1
fi

echo ""
kubectl get po -n query --show-labels
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 01 verifier: grades the files byte-for-byte-ish, the way
# exam graders do.
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying output-formatting scenario 01 ==="

# file 1: bare tier=web names
if [ -f /root/web-pods.txt ]; then
  WANT=$(kubectl get po -n query -l tier=web -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' | sort)
  GOT=$(sort /root/web-pods.txt | sed '/^$/d')
  [ "$GOT" = "$WANT" ] && ok "web-pods.txt exact (bare names, web pods only)" \
    || bad "web-pods.txt content wrong (check pod/ prefixes, headers, extra pods)"
else bad "/root/web-pods.txt missing"; fi

# file 2: NAME IMAGE table with header
if [ -f /root/images.txt ]; then
  head -1 /root/images.txt | grep -qE '^NAME +IMAGE *$' \
    && ok "images.txt header row is NAME IMAGE" \
    || bad "images.txt first line is not the NAME IMAGE header"
  ROWS=$(( $(wc -l < /root/images.txt) - 1 ))
  [ "$ROWS" = "5" ] && ok "images.txt has 5 data rows" \
    || bad "images.txt has $ROWS data rows (want 5)"
  grep -q "web-a" /root/images.txt && grep -q "nginx:1.27" /root/images.txt \
    && grep -q "busybox:1.36" /root/images.txt \
    && ok "images.txt carries the right names and images" \
    || bad "images.txt missing expected names/images"
else bad "/root/images.txt missing"; fi

# file 3: node osImage values present
if [ -f /root/os.txt ]; then
  MISSING=0
  while read -r OSI; do
    grep -qF "$OSI" /root/os.txt || MISSING=1
  done < <(kubectl get no -o jsonpath='{range .items[*]}{.status.nodeInfo.osImage}{"\n"}{end}')
  [ "$MISSING" = "0" ] && ok "os.txt contains every node's osImage" \
    || bad "os.txt missing at least one node's osImage"
else bad "/root/os.txt missing"; fi

# file 4: the oldest pod (deterministically web-a)
if [ -f /root/oldest.txt ]; then
  GOT=$(tr -d '[:space:]' < /root/oldest.txt)
  [ "$GOT" = "web-a" ] && ok "oldest.txt names web-a" \
    || bad "oldest.txt says '$GOT' (want web-a; check sort direction and prefix)"
else bad "/root/oldest.txt missing"; fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup
set -u
echo "🧹 Cleaning up output-formatting scenario 01..."
kubectl delete namespace query --ignore-not-found 2>/dev/null || true
rm -f /root/web-pods.txt /root/images.txt /root/os.txt /root/oldest.txt
echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
