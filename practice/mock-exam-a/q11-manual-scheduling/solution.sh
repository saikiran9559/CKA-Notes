#!/usr/bin/env bash
# Q11 solution.
# Exam path:
#   1. stop: mv the static pod manifest OUT of /etc/kubernetes/manifests
#      (kubelet watches that dir and kills the pod); watch crictl ps
#   2. k run manual-schedule --image=httpd:2-alpine -> stays Pending,
#      nodeName empty: nobody assigns a node
#   3. "be the scheduler": all it does is set spec.nodeName. nodeName
#      is immutable on a live pod, so: dump YAML, add nodeName,
#      delete + re-create. This bypasses the taint check, hence no
#      toleration needed; that asymmetry is the whole lesson.
#   4. mv the manifest back, scheduler returns, second pod gets
#      node01 automatically (controlplane is tainted).
set -euo pipefail

CP=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')

# 1. stop the scheduler
mv /etc/kubernetes/manifests/kube-scheduler.yaml /etc/kubernetes/kube-scheduler.yaml
echo "waiting for the scheduler pod to disappear..."
for i in $(seq 1 30); do
  kubectl -n kube-system get pod 2>/dev/null | grep -q "kube-scheduler.*Running" || break
  sleep 2
done

# 2. pod stays Pending without a scheduler
kubectl run manual-schedule --image=httpd:2-alpine
sleep 3
kubectl get pod manual-schedule -o wide    # NODE must be <none>

# 3. manual scheduling: re-create with nodeName set
kubectl get pod manual-schedule -o yaml > /tmp/q11-pod.yaml
kubectl delete pod manual-schedule --force --grace-period=0
sed -i "/^spec:/a\\  nodeName: ${CP}" /tmp/q11-pod.yaml
kubectl create -f /tmp/q11-pod.yaml
kubectl wait --for=condition=Ready pod/manual-schedule --timeout=120s
kubectl get pod manual-schedule -o wide    # NODE = controlplane

# 4. revive the scheduler and prove it schedules
mv /etc/kubernetes/kube-scheduler.yaml /etc/kubernetes/manifests/kube-scheduler.yaml
for i in $(seq 1 30); do
  kubectl -n kube-system get pod 2>/dev/null | grep "kube-scheduler" | grep -q Running && break
  sleep 2
done
kubectl run manual-schedule2 --image=httpd:2-alpine
kubectl wait --for=condition=Ready pod/manual-schedule2 --timeout=120s
kubectl get pods -o wide | grep manual-schedule

echo "done; run: bash lab.sh verify"
