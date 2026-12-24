#!/usr/bin/env bash
# Scenario 06 solution.
# Exam source: docs search "local volumes"; the Volumes concepts page
# carries a complete local PV example including the nodeAffinity block.
set -euo pipefail

TARGET=$(cat /tmp/.local-pv-target)

# note: this heredoc is UNQUOTED so $TARGET interpolates; the docs
# example hardcodes the node name instead.
kubectl apply -f - <<EOF
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: local-disks
provisioner: kubernetes.io/no-provisioner
volumeBindingMode: WaitForFirstConsumer
---
apiVersion: v1
kind: PersistentVolume
metadata:
  name: local-pv
spec:
  capacity:
    storage: 1Gi
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: local-disks
  local:
    path: /mnt/local-disk
  nodeAffinity:                     # MANDATORY for local PVs
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values: ["$TARGET"]
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: local-claim
  namespace: localns
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: local-disks
  resources:
    requests:
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: local-pod
  namespace: localns
spec:
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: disk
      mountPath: /disk
  volumes:
  - name: disk
    persistentVolumeClaim:
      claimName: local-claim
EOF

# WaitForFirstConsumer: pod first, bind follows
echo "waiting (pod schedules -> claim binds)..."
kubectl wait --for=condition=Ready pod/local-pod -n localns --timeout=120s
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/local-claim -n localns --timeout=60s

# task 5: the proof write
kubectl exec local-pod -n localns -- sh -c 'echo pinned > /disk/proof.txt'

kubectl get pv,pvc -n localns
kubectl get pod local-pod -n localns -o wide
echo "done; run: bash lab.sh verify"
