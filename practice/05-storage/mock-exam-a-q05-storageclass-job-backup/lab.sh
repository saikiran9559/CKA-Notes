#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# mock-exam-a/q05-storageclass-job-backup - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup

LPP_URL="https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.30/deploy/local-path-storage.yaml"

do_setup() {
set -euo pipefail

echo "🔧 Setting up Q5: StorageClass + backup Job..."

# install the local-path provisioner (idempotent)
kubectl apply -f "$LPP_URL"
kubectl rollout status -n local-path-storage deploy/local-path-provisioner --timeout=120s

kubectl create namespace project-bern --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete job backup-runner -n project-bern --ignore-not-found 2>/dev/null || true
kubectl delete pvc backup-pvc -n project-bern --ignore-not-found 2>/dev/null || true
kubectl delete sc local-backup --ignore-not-found 2>/dev/null || true
for PV in $(kubectl get pv -o jsonpath='{range .items[?(@.spec.storageClassName=="local-backup")]}{.metadata.name}{"\n"}{end}' 2>/dev/null); do
  kubectl delete pv "$PV" --ignore-not-found 2>/dev/null || true
done

mkdir -p /opt/course/5
cat > /opt/course/5/backup.yaml <<'EOF'
apiVersion: batch/v1
kind: Job
metadata:
  name: backup-runner
  namespace: project-bern
spec:
  backoffLimit: 2
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: backup
        image: busybox:1.36
        command:
        - sh
        - -c
        - "cp /etc/hostname /backup/backup.txt && echo backup written && ls -l /backup"
        volumeMounts:
        - name: backup-vol
          mountPath: /backup
      volumes:
      - name: backup-vol
        emptyDir: {}
EOF

# prove the broken-ish starting state: job runs but backs up nowhere durable
kubectl get ns project-bern >/dev/null
[ -s /opt/course/5/backup.yaml ]

touch /tmp/.mock-q05-setup
echo ""
echo "📋 The Job template is at /opt/course/5/backup.yaml (currently emptyDir)."
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying Q5 ==="

check "SC local-backup provisioner"   "$(jp sc local-backup -o jsonpath='{.provisioner}')" "rancher.io/local-path"
check "SC volumeBindingMode"          "$(jp sc local-backup -o jsonpath='{.volumeBindingMode}')" "WaitForFirstConsumer"
check "SC reclaimPolicy Retain"       "$(jp sc local-backup -o jsonpath='{.reclaimPolicy}')" "Retain"

check "PVC backup-pvc Bound"          "$(jp pvc backup-pvc -n project-bern -o jsonpath='{.status.phase}')" "Bound"
check "PVC requests 50Mi"             "$(jp pvc backup-pvc -n project-bern -o jsonpath='{.spec.resources.requests.storage}')" "50Mi"
check "PVC uses class local-backup"   "$(jp pvc backup-pvc -n project-bern -o jsonpath='{.spec.storageClassName}')" "local-backup"

PV=$(jp pvc backup-pvc -n project-bern -o jsonpath='{.spec.volumeName}')
if [ -n "$PV" ]; then
  # dynamically provisioned PVs carry the provisioned-by annotation
  ANN=$(jp pv "$PV" -o jsonpath='{.metadata.annotations.pv\.kubernetes\.io/provisioned-by}')
  case "$ANN" in
    *local-path*) ok "PV $PV was dynamically provisioned" ;;
    *) bad "PV $PV does not look dynamically provisioned (annotation: '${ANN:-<none>}')" ;;
  esac
  check "PV reclaimPolicy Retain"     "$(jp pv "$PV" -o jsonpath='{.spec.persistentVolumeReclaimPolicy}')" "Retain"
else
  bad "PVC has no bound PV"
fi

check "Job backup-runner succeeded"   "$(jp job backup-runner -n project-bern -o jsonpath='{.status.succeeded}')" "1"
CLAIMS=$(jp job backup-runner -n project-bern \
  -o jsonpath='{.spec.template.spec.volumes[*].persistentVolumeClaim.claimName}')
case " $CLAIMS " in
  *" backup-pvc "*) ok "Job pod mounts claim backup-pvc" ;;
  *) bad "Job pod mounts claim backup-pvc (got: '${CLAIMS:-<none>}')" ;;
esac

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
set -u
echo "🧹 Cleaning up Q5..."
kubectl delete job backup-runner -n project-bern --ignore-not-found 2>/dev/null || true
kubectl delete pvc backup-pvc -n project-bern --ignore-not-found 2>/dev/null || true
for PV in $(kubectl get pv -o jsonpath='{range .items[?(@.spec.storageClassName=="local-backup")]}{.metadata.name}{"\n"}{end}' 2>/dev/null); do
  kubectl delete pv "$PV" --ignore-not-found 2>/dev/null || true
done
kubectl delete sc local-backup --ignore-not-found 2>/dev/null || true
kubectl delete namespace project-bern --ignore-not-found 2>/dev/null || true
rm -rf /opt/course/5 || true
rm -f /tmp/.mock-q05-setup || true
# local-path provisioner left installed on purpose
echo "✅ Q5 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
