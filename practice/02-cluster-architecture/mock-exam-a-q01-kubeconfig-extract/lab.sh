#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q01-kubeconfig-extract - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q1: kubeconfig extraction..."

mkdir -p /opt/course/1
rm -f /opt/course/1/contexts /opt/course/1/current-context /opt/course/1/cert

# generate two throwaway client certs for the fake users
openssl req -x509 -newkey rsa:2048 -keyout /tmp/.mock-q01-0027.key \
  -out /tmp/.mock-q01-0027.pem -days 365 -nodes \
  -subj "/CN=account-0027" >/dev/null 2>&1
openssl req -x509 -newkey rsa:2048 -keyout /tmp/.mock-q01-0028.key \
  -out /tmp/.mock-q01-0028.pem -days 365 -nodes \
  -subj "/CN=account-0028" >/dev/null 2>&1

CERT27=$(base64 -w0 /tmp/.mock-q01-0027.pem)
KEY27=$(base64 -w0 /tmp/.mock-q01-0027.key)
CERT28=$(base64 -w0 /tmp/.mock-q01-0028.pem)
KEY28=$(base64 -w0 /tmp/.mock-q01-0028.key)
CA=$(base64 -w0 /etc/kubernetes/pki/ca.crt)

cat > /opt/course/1/kubeconfig <<EOF
apiVersion: v1
kind: Config
preferences: {}
clusters:
- cluster:
    certificate-authority-data: ${CA}
    server: https://10.30.110.30:6443
  name: kubernetes
contexts:
- context:
    cluster: kubernetes
    user: admin@internal
  name: cluster-admin
- context:
    cluster: kubernetes
    user: account-0027@internal
  name: cluster-w100
- context:
    cluster: kubernetes
    user: account-0028@internal
  name: cluster-w200
current-context: cluster-w200
users:
- name: admin@internal
  user:
    client-certificate-data: ${CERT28}
    client-key-data: ${KEY28}
- name: account-0027@internal
  user:
    client-certificate-data: ${CERT27}
    client-key-data: ${KEY27}
- name: account-0028@internal
  user:
    client-certificate-data: ${CERT28}
    client-key-data: ${KEY28}
EOF

# prove the file is a readable kubeconfig before declaring ready
if ! kubectl --kubeconfig /opt/course/1/kubeconfig config get-contexts >/dev/null 2>&1; then
  echo "❌ ERROR: generated kubeconfig is not parseable; rerun setup."
  exit 1
fi

sha256sum /opt/course/1/kubeconfig | awk '{print $1}' > /tmp/.mock-q01-kubeconfig-sha
touch /tmp/.mock-q01-setup

echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }

echo "=== Verifying Q1 ==="

# contexts file: same three names, any order, one per line
WANT=$(printf "cluster-admin\ncluster-w100\ncluster-w200")
GOT=$(sort /opt/course/1/contexts 2>/dev/null | sed '/^$/d')
check "/opt/course/1/contexts holds the 3 context names" "$GOT" "$WANT"

CUR=$(tr -d '[:space:]' < /opt/course/1/current-context 2>/dev/null)
check "/opt/course/1/current-context" "$CUR" "cluster-w200"

# cert: compare certificate fingerprints, tolerant to trailing newlines
FP_WANT=$(openssl x509 -noout -fingerprint -in /tmp/.mock-q01-0027.pem 2>/dev/null)
FP_GOT=$(openssl x509 -noout -fingerprint -in /opt/course/1/cert 2>/dev/null)
if [ -n "$FP_GOT" ] && [ "$FP_GOT" = "$FP_WANT" ]; then
  ok "/opt/course/1/cert is the decoded cert of account-0027@internal"
else
  bad "/opt/course/1/cert missing, not PEM, or wrong user's cert"
fi

SHA_NOW=$(sha256sum /opt/course/1/kubeconfig 2>/dev/null | awk '{print $1}')
SHA_ORIG=$(cat /tmp/.mock-q01-kubeconfig-sha 2>/dev/null)
check "kubeconfig file unchanged" "$SHA_NOW" "$SHA_ORIG"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q1..."
rm -rf /opt/course/1 || true
rm -f /tmp/.mock-q01-0027.pem /tmp/.mock-q01-0027.key \
      /tmp/.mock-q01-0028.pem /tmp/.mock-q01-0028.key \
      /tmp/.mock-q01-kubeconfig-sha /tmp/.mock-q01-setup || true
echo "✅ Q1 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
