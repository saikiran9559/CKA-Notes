#!/usr/bin/env bash
# Q12 solution.
# Generic ephemeral volume = a PVC template embedded in the Pod spec.
# The ephemeral controller creates the PVC as <pod>-<volume>
# (renderer-cache-vol), sets an ownerReference to the Pod, and the
# normal provisioner (local-path) binds it. Pod deleted -> PVC
# garbage-collected. Compared to emptyDir you get StorageClass
# control, size requests and (where supported) snapshots.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: renderer
  namespace: project-vault
spec:
  containers:
  - name: renderer
    image: busybox:1.36
    command: ["sh", "-c", "date > /scratch/started; sleep 1d"]
    volumeMounts:
    - name: cache-vol
      mountPath: /scratch
  volumes:
  - name: cache-vol
    ephemeral:
      volumeClaimTemplate:
        spec:
          accessModes: ["ReadWriteOnce"]
          storageClassName: local-path
          resources:
            requests:
              storage: 200Mi
EOF

kubectl wait --for=condition=Ready pod/renderer -n project-vault --timeout=120s

kubectl get pvc -n project-vault
kubectl get pvc -n project-vault -o jsonpath='{.items[0].metadata.name}' \
  > /opt/course/12/pvc-name.txt
cat /opt/course/12/pvc-name.txt; echo
echo "done; run: bash lab.sh verify"
