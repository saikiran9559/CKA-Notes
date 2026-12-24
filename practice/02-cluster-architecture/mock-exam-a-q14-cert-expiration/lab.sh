#!/usr/bin/env bash
# mock-exam-a/q14-cert-expiration - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q14: certificate validity..."

if [ ! -f /etc/kubernetes/pki/apiserver.crt ]; then
  echo "❌ ERROR: /etc/kubernetes/pki/apiserver.crt not found; run on the controlplane."
  exit 1
fi

mkdir -p /opt/course/14
rm -f /opt/course/14/expiration /opt/course/14/kubeadm-renew-certs.sh

touch /tmp/.mock-q14-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q14 ==="

WANT=$(openssl x509 -noout -enddate -in /etc/kubernetes/pki/apiserver.crt | cut -d= -f2)
GOT=$(cat /opt/course/14/expiration 2>/dev/null | head -1 | sed 's/^notAfter=//' | sed 's/^ *//;s/ *$//')
# compare as normalized timestamps to tolerate formatting differences
TS_WANT=$(date -d "$WANT" +%s 2>/dev/null || echo want)
TS_GOT=$(date -d "$GOT" +%s 2>/dev/null || echo got)
if [ "$TS_WANT" = "$TS_GOT" ]; then
  ok "expiration matches apiserver.crt notAfter ($WANT)"
else
  bad "expiration mismatch (file: '${GOT:-<empty>}', cert: '$WANT')"
fi

F=/opt/course/14/kubeadm-renew-certs.sh
if [ -s "$F" ] && grep -Eq 'kubeadm +certs +renew +apiserver([^-]|$)' "$F"; then
  ok "renew script contains: kubeadm certs renew apiserver"
else
  bad "renew script missing or does not contain 'kubeadm certs renew apiserver'"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q14..."
rm -rf /opt/course/14 || true
rm -f /tmp/.mock-q14-setup || true
echo "✅ Q14 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
