#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q02-csr-new-user - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q2: CSR user onboarding..."

kubectl create namespace project-jupiter --dry-run=client -o yaml | kubectl apply -f -
kubectl delete csr jane --ignore-not-found 2>/dev/null || true
kubectl delete role jane-access -n project-jupiter --ignore-not-found 2>/dev/null || true
kubectl delete rolebinding jane-access -n project-jupiter --ignore-not-found 2>/dev/null || true

mkdir -p /opt/course/2
rm -f /opt/course/2/jane.crt /opt/course/2/jane.kubeconfig

# jane's key + CSR (3072 bit per current k8s docs)
openssl genrsa -out /opt/course/2/jane.key 3072 2>/dev/null
openssl req -new -key /opt/course/2/jane.key \
  -out /opt/course/2/jane.csr -subj "/CN=jane" 2>/dev/null

# something for jane to list later
kubectl -n project-jupiter create deployment jupiter-web \
  --image=nginx:1-alpine --replicas=1 --dry-run=client -o yaml | kubectl apply -f -

# prove the inputs parse
openssl req -in /opt/course/2/jane.csr -noout -subject | grep -q jane

touch /tmp/.mockb-q02-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q2 ==="

check "CSR signerName" "$(jp csr jane -o jsonpath='{.spec.signerName}')" "kubernetes.io/kube-apiserver-client"
US=$(jp csr jane -o jsonpath='{.spec.usages[*]}')
case "$US" in *"client auth"*) ok "CSR usages include client auth" ;; *) bad "CSR usages (got: '$US')" ;; esac
check "CSR expirationSeconds" "$(jp csr jane -o jsonpath='{.spec.expirationSeconds}')" "86400"
COND=$(jp csr jane -o jsonpath='{.status.conditions[?(@.type=="Approved")].status}')
check "CSR approved" "$COND" "True"
ISSUED=$(jp csr jane -o jsonpath='{.status.certificate}')
[ -n "$ISSUED" ] && ok "certificate issued" || bad "no certificate in CSR status"

CN=$(openssl x509 -noout -subject -in /opt/course/2/jane.crt 2>/dev/null)
case "$CN" in *"CN = jane"*|*"CN=jane"*) ok "jane.crt has CN=jane" ;; *) bad "jane.crt missing or wrong CN ('$CN')" ;; esac

RES=$(jp role jane-access -n project-jupiter -o jsonpath='{.rules[*].resources[*]}' | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')
check "Role resources" "$RES" "deployments pods"
check "RoleBinding subject is User jane" \
  "$(jp rolebinding jane-access -n project-jupiter -o jsonpath='{.subjects[0].kind}/{.subjects[0].name}')" "User/jane"

# live checks through the built kubeconfig
KC=/opt/course/2/jane.kubeconfig
if [ -s "$KC" ]; then
  WHO=$(kubectl --kubeconfig "$KC" auth whoami -o jsonpath='{.status.userInfo.username}' 2>/dev/null)
  check "kubeconfig authenticates as jane" "$WHO" "jane"
  kubectl --kubeconfig "$KC" get pods -n project-jupiter >/dev/null 2>&1 \
    && ok "jane can list pods in project-jupiter" \
    || bad "jane cannot list pods in project-jupiter"
  [ "$(kubectl --kubeconfig "$KC" auth can-i delete pods -n project-jupiter 2>/dev/null)" = "no" ] \
    && ok "jane cannot delete pods (least privilege)" \
    || bad "jane can delete pods; verbs too wide"
else
  bad "$KC missing or empty"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q2..."
kubectl delete csr jane --ignore-not-found 2>/dev/null || true
kubectl delete namespace project-jupiter --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/2 || true
rm -f /tmp/.mockb-q02-setup || true
echo "✅ Q2 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
