# Drill 2 walkthrough: bootstrap the cluster with kubeadm init

`solution.sh` runs the fix end to end; this file explains each step
and WHY each one follows from the previous one's output.

## The mental model first

`kubeadm init` does not give you a usable cluster; it gives you a
control plane plus a printed checklist. The sequence to burn into
muscle memory is: init (with the pod CIDR) -> kubeconfig for your
user -> CNI -> untaint. Two states along the way LOOK like failures
but are normal: the kubelet crash-looping before init, and the node
sitting NotReady with CoreDNS Pending after init. Both resolve
themselves once the next step lands. The init output itself prints
the mkdir/cp/chown block and the join command; read it instead of
recalling it.

## Step 1: record the command, then run it

```bash
mkdir -p /opt/course/r2
echo 'kubeadm init --pod-network-cidr=10.244.0.0/16' > /opt/course/r2/init-command.sh
swapoff -a || true
kubeadm init --pod-network-cidr=10.244.0.0/16
```

Expected: preflight checks pass, then a couple of minutes of
component startup, ending with "Your Kubernetes control-plane has
initialized successfully!" plus the next-steps block. The task says
write the command BEFORE running it, so the echo comes first. The
CIDR `10.244.0.0/16` is dictated because flannel defaults to exactly
that range; a mismatch means pods get IPs the CNI will not route.
`swapoff -a` preempts the swap preflight failure. If init dies
half-way: `kubeadm reset -f` and retry.

## Step 2: kubectl access exactly as the init output instructs

```bash
mkdir -p "$HOME/.kube"
cp /etc/kubernetes/admin.conf "$HOME/.kube/config"
chown "$(id -u):$(id -g)" "$HOME/.kube/config"
export KUBECONFIG="$HOME/.kube/config"
```

Expected: `kubectl get nodes` now answers, showing the node as
NotReady. That NotReady is the pointer to the next step: the kubelet
reports "container runtime network not ready" until a CNI plugin
exists. Nothing is broken yet.

## Step 3: install the flannel CNI

```bash
kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
kubectl wait --for=condition=Ready "node/$NODE" --timeout=180s
```

Expected: a kube-flannel namespace with a DaemonSet appears, and
within a minute or two the wait returns with the node Ready. CoreDNS
flips from Pending to Running at the same moment, because CoreDNS
pods need a pod network to be scheduled onto. Ready node, but can it
run YOUR workloads? Not yet: control-plane nodes carry a NoSchedule
taint.

## Step 4: remove the control-plane taint

```bash
kubectl taint node "$NODE" node-role.kubernetes.io/control-plane:NoSchedule-
```

Expected: `node/<name> untainted`. The trailing minus is the removal
operator. This is a single-node cluster, so without this step every
normal pod would stay Pending forever with a "node(s) had untolerated
taint" scheduling event.

## Step 5: the proof pod

```bash
kubectl run bootstrap-check --image=nginx:1-alpine
kubectl wait --for=condition=Ready pod/bootstrap-check --timeout=120s
```

Expected: the wait returns and the pod shows Running with an IP from
10.244.0.0/16. This single pod proves the whole chain: scheduler
works, taint is gone, CNI assigns addresses, runtime pulls and starts
containers.

## Step 6: prove it

```bash
kubectl get nodes
kubectl get pods -A | head -15
bash lab.sh verify
```

Expected: node Ready, flannel and CoreDNS Running, bootstrap-check
Running, verify all green.

## What to remember for the exam

- The init output IS the runbook: it prints the kubeconfig block and
  the join command verbatim. Scroll up and copy instead of typing
  from memory.
- NotReady after init is NORMAL until a CNI is applied; do not start
  debugging the kubelet. CoreDNS Pending is the same story.
- The `--pod-network-cidr` must match the CNI's expectation; flannel
  wants `10.244.0.0/16` out of the box.
- Taint removal syntax: repeat the full taint and append a minus,
  `node-role.kubernetes.io/control-plane:NoSchedule-`.
- When a task says "record the command you ran", write the file FIRST
  so a half-failed attempt still scores those points.
