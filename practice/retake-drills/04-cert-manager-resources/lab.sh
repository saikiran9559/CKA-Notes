#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# retake-drills/04-cert-manager-resources - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

CM_URL="https://github.com/cert-manager/cert-manager/releases/latest/download/cert-manager.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Drill 4: installing cert-manager (takes ~90s)..."

kubectl apply -f "$CM_URL"
for D in cert-manager cert-manager-cainjector cert-manager-webhook; do
  kubectl -n cert-manager rollout status deploy/$D --timeout=180s
done
# webhook needs a moment after Ready before it accepts CRs
sleep 10

kubectl create namespace project-tls --dry-run=client -o yaml | kubectl apply -f -
kubectl delete certificate web-cert -n project-tls --ignore-not-found 2>/dev/null || true
kubectl delete clusterissuer selfsigned-issuer --ignore-not-found 2>/dev/null || true
kubectl delete secret web-cert-tls -n project-tls --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/r4
rm -f /opt/course/r4/crds.txt /opt/course/r4/api-resources.txt \
      /opt/course/r4/subject-doc.txt /opt/course/r4/certs.txt

# prove the operator is actually functional
kubectl get crd certificates.cert-manager.io >/dev/null

touch /tmp/.retake-r4-setup
echo ""
echo "✅ Environment ready (cert-manager running). Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Drill 4 ==="

F=/opt/course/r4/crds.txt
WANT=$(kubectl get crd -o name | grep 'cert-manager.io' | cut -d/ -f2 | sort)
GOT=$(sed 's|^customresourcedefinition[^/]*/||' "$F" 2>/dev/null | sed '/^$/d' | sort)
if [ -n "$GOT" ] && [ "$GOT" = "$WANT" ]; then
  ok "crds.txt lists exactly the cert-manager CRDs"
else
  bad "crds.txt does not match the cluster's cert-manager CRDs"
fi

F=/opt/course/r4/api-resources.txt
if [ -s "$F" ] && grep -q 'certificaterequests' "$F" && grep -q 'clusterissuers' "$F" \
   && ! grep -qE '^pods? ' "$F"; then
  ok "api-resources.txt holds the cert-manager.io group listing"
else
  bad "api-resources.txt missing or not filtered to the cert-manager.io group"
fi

F=/opt/course/r4/subject-doc.txt
if [ -s "$F" ] && grep -qi 'subject' "$F" && grep -qiE 'X509|organizations|FIELDS' "$F"; then
  ok "subject-doc.txt is the explain output for certificate.spec.subject"
else
  bad "subject-doc.txt missing or not kubectl explain certificate.spec.subject"
fi

CI=$(jp clusterissuer selfsigned-issuer -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')
check "ClusterIssuer selfsigned-issuer Ready" "$CI" "True"

C="certificate web-cert -n project-tls"
check "Certificate Ready" "$(jp $C -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" "True"
check "secretName web-cert-tls" "$(jp $C -o jsonpath='{.spec.secretName}')" "web-cert-tls"
check "dnsName web.example.local" "$(jp $C -o jsonpath='{.spec.dnsNames[0]}')" "web.example.local"
check "duration 2160h" "$(jp $C -o jsonpath='{.spec.duration}')" "2160h0m0s"
check "issuerRef ClusterIssuer/selfsigned-issuer" \
  "$(jp $C -o jsonpath='{.spec.issuerRef.kind}/{.spec.issuerRef.name}')" "ClusterIssuer/selfsigned-issuer"
check "issued secret exists, type tls" \
  "$(jp secret web-cert-tls -n project-tls -o jsonpath='{.type}')" "kubernetes.io/tls"

F=/opt/course/r4/certs.txt
if [ -s "$F" ] && grep -qE '^NAME +SECRET' "$F" \
   && grep -E '^web-cert +web-cert-tls' "$F" >/dev/null; then
  ok "certs.txt is the custom-columns output with NAME and SECRET"
else
  bad "certs.txt missing, or not custom-columns NAME/SECRET output"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Drill 4..."
kubectl delete namespace project-tls --ignore-not-found 2>/dev/null || true
kubectl delete clusterissuer selfsigned-issuer --ignore-not-found 2>/dev/null || true
kubectl delete -f "$CM_URL" --ignore-not-found >/dev/null 2>&1 || true
rm -rf /opt/course/r4 || true
rm -f /tmp/.retake-r4-setup || true
echo "✅ Drill 4 cleaned up (cert-manager removed)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
