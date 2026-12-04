#!/usr/bin/env bash
# Q12 solution.
# Key realizations:
#   - a single Pod can mount MANY PVCs; ReadWriteOnce limits
#     node-attachment, not mounts within one pod
#   - classless matching is what storageClassName old-data/new-data
#     prevents: each PVC can only bind its matching PV
#   - cp -a /old/. /new/ copies dotfiles too; cp -a /old/* misses them
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: new-data-pv
spec:
  capacity:
    storage: 2Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: new-data
  hostPath:
    path: /opt/data-new
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: new-data-pvc
  namespace: project-disk
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: new-data
  resources:
    requests:
      storage: 2Gi
---
apiVersion: batch/v1
kind: Job
metadata:
  name: migrate-data
  namespace: project-disk
spec:
  backoffLimit: 2
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: migrate
        image: busybox:1.36
        command: ["sh", "-c", "cp -a /old/. /new/ && echo copied: && ls -l /new"]
        volumeMounts:
        - name: old
          mountPath: /old
          readOnly: true          # the source is never written
        - name: new
          mountPath: /new
      volumes:
      - name: old
        persistentVolumeClaim:
          claimName: old-data-pvc
      - name: new
        persistentVolumeClaim:
          claimName: new-data-pvc
EOF

kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/new-data-pvc -n project-disk --timeout=60s
kubectl wait --for=condition=complete job/migrate-data -n project-disk --timeout=120s

kubectl -n project-disk logs job/migrate-data
echo "done; run: bash lab.sh verify"
