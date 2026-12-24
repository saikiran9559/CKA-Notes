#!/usr/bin/env bash
# mock-exam-c/q17-join-token - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q17: join preparation..."

if [ ! -f /etc/kubernetes/pki/ca.crt ]; then
  echo "❌ ERROR: run on the controlplane."
  exit 1
fi

mkdir -p /opt/course/17
rm -f /opt/course/17/join-command.sh /opt/course/17/ca-hash.txt

# record tokens that exist BEFORE, to detect the student's new one
kubeadm token list 2>/dev/null | awk 'NR>1{print $1}' | sort > /tmp/.mockc-q17-before

touch /tmp/.mockc-q17-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying Q17 ==="

F=/opt/course/17/join-command.sh
TOKEN=$(grep -oE '[a-z0-9]{6}\.[a-z0-9]{16}' "$F" 2>/dev/null | head -1)
if [ -s "$F" ] && grep -q 'kubeadm join' "$F" && [ -n "$TOKEN" ]; then
  ok "join-command.sh holds a kubeadm join command with a token"
else
  bad "join-command.sh missing, or no 'kubeadm join' with a token inside"
fi

if [ -n "${TOKEN:-}" ]; then
  if kubeadm token list 2>/dev/null | awk '{print $1}' | grep -q "^${TOKEN}$"; then
    ok "token ${TOKEN%%.*}.* exists in kubeadm token list"
  else
    bad "the token in the file does not exist in the cluster"
  fi
  if grep -q "^${TOKEN}$" /tmp/.mockc-q17-before 2>/dev/null; then
    bad "token existed before setup; create a NEW one"
  else
    ok "token is newly created"
  fi
  TTL=$(kubeadm token list 2>/dev/null | awk -v t="$TOKEN" '$1==t{print $2}')
  case "$TTL" in
    *h*|*m*) ok "token has a limited TTL ($TTL)" ;;
    *) bad "token TTL looks wrong (got: '${TTL:-none}', want ~2h)" ;;
  esac
fi

TRUTH=$(openssl x509 -pubkey -in /etc/kubernetes/pki/ca.crt \
  | openssl rsa -pubin -outform der 2>/dev/null \
  | openssl dgst -sha256 -hex | sed 's/^.* //')
GOT=$(tr -d '[:space:]' < /opt/course/17/ca-hash.txt 2>/dev/null | sed 's/^sha256://')
[ -n "$GOT" ] && [ "$GOT" = "$TRUTH" ] \
  && ok "ca-hash.txt matches the real CA public key hash" \
  || bad "ca-hash.txt does not match the computed CA hash"
grep -q "$TRUTH" "$F" 2>/dev/null \
  && ok "join command carries the same CA hash" \
  || bad "join command hash differs from the CA hash"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q17..."
# delete tokens created after setup
if [ -f /tmp/.mockc-q17-before ]; then
  for T in $(kubeadm token list 2>/dev/null | awk 'NR>1{print $1}'); do
    grep -q "^${T}$" /tmp/.mockc-q17-before || kubeadm token delete "$T" 2>/dev/null || true
  done
fi
rm -rf /opt/course/17 || true
rm -f /tmp/.mockc-q17-setup /tmp/.mockc-q17-before || true
echo "✅ Q17 cleaned up (new tokens revoked)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
