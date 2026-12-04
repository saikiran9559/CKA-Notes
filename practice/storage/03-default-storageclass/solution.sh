#!/usr/bin/env bash
# Scenario 03 solution.
# Exam sources: docs "storage classes" (SC skeleton) and
# "change default storage class" (the two patch commands).
set -euo pipefail

# 1. the new class
kubectl apply -f - <<'EOF'
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: slow-storage
provisioner: rancher.io/local-path
reclaimPolicy: Delete
volumeBindingMode: WaitForFirstConsumer
EOF

# 2. flip the default: exactly one class may carry the annotation
kubectl patch sc local-path   -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"false"}}}'
kubectl patch sc slow-storage -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
kubectl get sc    # (default) must appear only on slow-storage

# 3+4. claim WITHOUT a class (inherits the new default) + pod.
# ORDER MATTERS vs the flip above: a PVC created before the flip
# would have been stamped with local-path forever.
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: quiet-claim
  namespace: scdemo
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 100Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: quiet-pod
  namespace: scdemo
spec:
  containers:
  - name: web
    image: nginx:1.27
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: quiet-claim
EOF

# WaitForFirstConsumer: the claim binds only once the pod schedules,
# so wait on the POD first, then the bind follows.
echo "waiting (WaitForFirstConsumer binds after the pod schedules)..."
kubectl wait --for=condition=Ready pod/quiet-pod -n scdemo --timeout=120s
kubectl wait --for=jsonpath='{.status.phase}'=Bound pvc/quiet-claim -n scdemo --timeout=60s

kubectl get sc,pvc -n scdemo
echo "done; run: bash lab.sh verify"
