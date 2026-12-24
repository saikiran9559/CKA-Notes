#!/usr/bin/env bash
# Q4 solution.
# Exam path: docs search "persistent volume" -> copy PV + PVC examples,
# strip storageClassName from BOTH (the binder matches empty class to
# empty class). Then a normal deployment with a persistentVolumeClaim
# volume.
# Trap: on clusters WITH a default StorageClass, an omitted
# storageClassName on the PVC gets defaulted and the PVC will chase a
# dynamically provisioned PV instead of earth-pv. If that happens, set
# storageClassName: "" explicitly on the PVC.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: earth-pv
spec:
  capacity:
    storage: 2Gi
  accessModes:
  - ReadWriteOnce
  hostPath:
    path: "/Volumes/Data"
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: earth-pvc
  namespace: project-t230
spec:
  accessModes:
  - ReadWriteOnce
  storageClassName: ""        # force static binding even with a default SC
  resources:
    requests:
      storage: 2Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: earth-web
  namespace: project-t230
  labels: {app: earth-web}
spec:
  replicas: 2
  selector:
    matchLabels: {app: earth-web}
  template:
    metadata:
      labels: {app: earth-web}
    spec:
      containers:
      - name: web
        image: httpd:2-alpine
        volumeMounts:
        - name: data
          mountPath: /tmp/earth-data
      volumes:
      - name: data
        persistentVolumeClaim:
          claimName: earth-pvc
EOF

kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/earth-pvc -n project-t230 --timeout=60s
kubectl rollout status -n project-t230 deploy/earth-web --timeout=120s
kubectl get pv,pvc,pod -n project-t230
echo "done; run: bash lab.sh verify"
