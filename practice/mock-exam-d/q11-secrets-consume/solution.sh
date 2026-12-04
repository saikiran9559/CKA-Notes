#!/usr/bin/env bash
# Q11 solution.
# The three secret interactions in one pod:
#   read  -> jsonpath + base64 -d (API stores data base64)
#   mount -> secret volume, one FILE per key, readOnly on the mount
#   env   -> secretKeyRef (value snapshotted at container start;
#            volumes update on secret change, env vars never do)
set -euo pipefail

kubectl -n project-secure get secret db-creds \
  -o jsonpath='{.data.password}' | base64 -d > /opt/course/11/password.txt
cat /opt/course/11/password.txt; echo

kubectl -n project-secure create secret generic api-key \
  --from-literal=key=K8S-D-11-KEY

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: vault-client
  namespace: project-secure
spec:
  containers:
  - name: client
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1d"]
    env:
    - name: API_KEY
      valueFrom:
        secretKeyRef:
          name: api-key
          key: key
    volumeMounts:
    - name: creds
      mountPath: /etc/creds
      readOnly: true
  volumes:
  - name: creds
    secret:
      secretName: db-creds
EOF

kubectl -n project-secure wait --for=condition=Ready pod/vault-client --timeout=120s
kubectl -n project-secure exec vault-client -- sh -c 'cat /etc/creds/password; echo; echo $API_KEY'
echo "done; run: bash lab.sh verify"
