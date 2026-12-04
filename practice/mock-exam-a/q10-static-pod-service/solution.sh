#!/usr/bin/env bash
# Q10 solution.
# Exam path: static pod == manifest file in /etc/kubernetes/manifests
# on the TARGET node (here: controlplane, where you already are).
# Generate with k run, add requests, write the file; kubelet picks it
# up in seconds. Then expose it; k expose copies the pod's labels
# into the Service selector, which avoids the classic
# "no endpoints because selector mismatch" trap.
set -euo pipefail

kubectl run my-static-pod --image=nginx:1-alpine \
  --dry-run=client -o yaml > /tmp/q10-pod.yaml

# add the requests (in the exam: edit in vim)
cat > /etc/kubernetes/manifests/my-static-pod.yaml <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: my-static-pod
  namespace: default
  labels:
    run: my-static-pod
spec:
  containers:
  - name: my-static-pod
    image: nginx:1-alpine
    resources:
      requests:
        cpu: 10m
        memory: 20Mi
EOF

CP=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
echo "waiting for kubelet to start the mirror pod..."
for i in $(seq 1 30); do
  kubectl get pod "my-static-pod-${CP}" >/dev/null 2>&1 && break
  sleep 2
done
kubectl wait --for=condition=Ready "pod/my-static-pod-${CP}" --timeout=120s

# expose the MIRROR pod so labels/selector line up automatically
kubectl expose pod "my-static-pod-${CP}" --name static-pod-service \
  --type=NodePort --port 80

NP=$(kubectl get svc static-pod-service -o jsonpath='{.spec.ports[0].nodePort}')
kubectl get svc static-pod-service
kubectl get endpoints static-pod-service
curl -s "localhost:${NP}" | head -4
echo "done; run: bash lab.sh verify"
