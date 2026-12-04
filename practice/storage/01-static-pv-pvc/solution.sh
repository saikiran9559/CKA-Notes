#!/usr/bin/env bash
# Scenario 01 solution: run end to end, then "lab.sh verify" goes green.
# In the exam you would copy pv/pvc/pod skeletons from the docs page
# "configure persistent volume storage" and edit names/sizes.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: app-pv
spec:
  capacity:
    storage: 1Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual            # the pairing string
  hostPath:
    path: /mnt/app-data
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: app-pvc
  namespace: storage-task
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual            # MUST match the PV; omitting it
  resources:                          # hands the claim to the default
    requests:                         # class = dynamic PV = wrong
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: web
  namespace: storage-task
spec:
  containers:
  - name: web
    image: nginx:1.27
    volumeMounts:
    - name: html
      mountPath: /usr/share/nginx/html
  volumes:
  - name: html
    persistentVolumeClaim:
      claimName: app-pvc
EOF

echo "waiting for the chain to come up..."
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/app-pvc -n storage-task --timeout=60s
kubectl wait --for=condition=Ready pod/web -n storage-task --timeout=120s

# task 4: write THROUGH the pod so the file lands on the hostPath
kubectl exec web -n storage-task -- sh -c 'echo persistent > /usr/share/nginx/html/index.html'

kubectl get pv app-pv
kubectl get pvc,pod -n storage-task
echo "done; run: bash lab.sh verify"
