#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-b/q08-crd-custom-resources - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q8: CRDs and custom resources..."

kubectl create namespace project-saturn --dry-run=client -o yaml | kubectl apply -f -
kubectl delete crd backups.ops.rebels.org --ignore-not-found 2>/dev/null || true
mkdir -p /opt/course/8
rm -f /opt/course/8/spec-fields.txt /opt/course/8/crds.txt

cat > /opt/course/8/crd.yaml <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: backups.ops.rebels.org
spec:
  group: ops.rebels.org
  scope: Namespaced
  names:
    kind: Backup
    plural: backups
    singular: backup
    shortNames: ["bkp"]
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            description: "BackupSpec defines what to back up and when."
            properties:
              target:
                type: string
                description: "Name of the datastore to back up."
              schedule:
                type: string
                description: "Backup schedule in cron format."
            required: ["target"]
EOF

# the CRD must NOT be installed yet; that is the student's job
if kubectl get crd backups.ops.rebels.org >/dev/null 2>&1; then
  echo "❌ ERROR: CRD already installed; rerun setup."
  exit 1
fi

touch /tmp/.mockb-q08-setup
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q8 ==="

EST=$(jp crd backups.ops.rebels.org -o jsonpath='{.status.conditions[?(@.type=="Established")].status}')
check "CRD backups.ops.rebels.org Established" "$EST" "True"

if [ -s /opt/course/8/spec-fields.txt ] \
   && grep -q 'BackupSpec defines what to back up' /opt/course/8/spec-fields.txt \
   && grep -q 'schedule' /opt/course/8/spec-fields.txt; then
  ok "spec-fields.txt holds the explain output for backups.spec"
else
  bad "spec-fields.txt missing or not the kubectl explain backups.spec output"
fi

check "Backup nightly-db target" \
  "$(jp backup nightly-db -n project-saturn -o jsonpath='{.spec.target}')" "postgres"
check "Backup nightly-db schedule" \
  "$(jp backup nightly-db -n project-saturn -o jsonpath='{.spec.schedule}')" "0 2 * * *"

if [ -s /opt/course/8/crds.txt ] && grep -q 'backups.ops.rebels.org' /opt/course/8/crds.txt; then
  ok "crds.txt lists backups.ops.rebels.org"
else
  bad "crds.txt missing or does not list the group's CRDs"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q8..."
kubectl delete crd backups.ops.rebels.org --ignore-not-found 2>/dev/null || true
kubectl delete namespace project-saturn --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/8 || true
rm -f /tmp/.mockb-q08-setup || true
echo "✅ Q8 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
