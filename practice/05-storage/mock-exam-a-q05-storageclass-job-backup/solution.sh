#!/usr/bin/env bash
# Q5 solution.
# Exam path:
#   k get sc                       # see how existing classes look
#   docs search "storage class"    # copy example; set reclaimPolicy
# "keep the PV retained even if the PVC is deleted" == reclaimPolicy:
# Retain ON THE STORAGECLASS (dynamic PVs inherit it at creation).
# WaitForFirstConsumer: the PVC stays Pending until the Job pod is
# scheduled; that is expected, not an error.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: local-backup
provisioner: rancher.io/local-path
reclaimPolicy: Retain                 # PV survives PVC deletion
volumeBindingMode: WaitForFirstConsumer
EOF

# adjust the Job: emptyDir -> PVC, plus the PVC itself.
# in the exam you would edit /opt/course/5/backup.yaml with vim;
# here is the finished file:
cat > /opt/course/5/backup.yaml <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: backup-pvc
  namespace: project-bern
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: local-backup
  resources:
    requests:
      storage: 50Mi
---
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
        persistentVolumeClaim:        # was: emptyDir: {}
          claimName: backup-pvc
EOF

# re-running a Job means delete + create (job specs are immutable)
kubectl delete job backup-runner -n project-bern --ignore-not-found
kubectl apply -f /opt/course/5/backup.yaml

kubectl wait --for=condition=complete job/backup-runner -n project-bern --timeout=120s
kubectl get sc local-backup
kubectl get pvc,pv -n project-bern 2>/dev/null; kubectl get pv | grep local-backup || true
echo "done; run: bash lab.sh verify"
