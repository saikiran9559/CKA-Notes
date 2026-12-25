# Q10 walkthrough: static pod plus NodePort Service

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A static pod is not created through the API server. The kubelet
watches `/etc/kubernetes/manifests/` on its node and runs whatever
pod manifests it finds there, then reports a read-only MIRROR pod to
the API with the node name appended (`my-static-pod-controlplane`).
Services know nothing about any of this: they select by label, same
as for any pod. So the task splits cleanly in two: write a correct
manifest file in the right directory, then create a Service whose
selector matches the pod's labels. The classic failure is a Service
with zero endpoints because the selector and labels do not line up.

## Step 1: generate the pod YAML, do not type it from scratch

```bash
kubectl run my-static-pod --image=nginx:1-alpine \
  --dry-run=client -o yaml > /tmp/q10-pod.yaml
```

Expected: a minimal Pod manifest in `/tmp/q10-pod.yaml` with the
label `run: my-static-pod` already set. That label matters later:
it is what the Service will select on. Now add the requests and
place the file where the kubelet looks.

## Step 2: write the manifest into /etc/kubernetes/manifests

On the controlplane (where the task wants the pod), the final file is:

```bash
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
```

Field by field: `namespace: default` is required because static pod
manifests default there anyway but the task names it explicitly;
`labels` must exist or the Service can never find an endpoint;
`resources.requests` carries the dictated 10m / 20Mi. No `nodeName`,
no scheduler involvement: the file's LOCATION is what picks the node.

## Step 3: wait for the mirror pod

```bash
CP=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
kubectl wait --for=condition=Ready "pod/my-static-pod-${CP}" --timeout=120s
```

Expected: the pod appears within seconds as
`my-static-pod-controlplane` and goes Ready. The suffix confirms the
kubelet (not the scheduler) created it. If nothing appears, the file
is in the wrong directory or the YAML is invalid; check
`journalctl -u kubelet` for parse errors.

## Step 4: expose the mirror pod

```bash
kubectl expose pod "my-static-pod-${CP}" --name static-pod-service \
  --type=NodePort --port 80
```

Expected: `service/static-pod-service exposed`. Why expose the
MIRROR pod instead of writing Service YAML by hand: `kubectl expose`
copies the pod's labels into the Service selector automatically,
which eliminates the "no endpoints because selector mismatch" trap
entirely.

## Step 5: check the endpoint before you curl

```bash
kubectl get svc static-pod-service
kubectl get endpoints static-pod-service
```

Expected: a NodePort Service on port 80 and ONE endpoint, the pod
IP on port 80. An empty endpoints list means label mismatch: fix
that before touching curl, because curl against a Service with no
endpoints just hangs and tells you nothing new.

## Step 6: prove it answers over the NodePort

```bash
NP=$(kubectl get svc static-pod-service -o jsonpath='{.spec.ports[0].nodePort}')
curl -s "localhost:${NP}" | head -4
bash lab.sh verify
```

Expected: the nginx welcome HTML, then all verify checks green.

## What to remember for the exam

- Static pod = manifest file in `/etc/kubernetes/manifests/` on the
  TARGET node; the kubelet runs it and the API shows a mirror pod
  named `<pod>-<node>`.
- You cannot `kubectl create` or `kubectl delete` a static pod via
  the API; the file is the source of truth.
- `kubectl expose pod <mirror-pod-name>` copies labels into the
  selector; it is the fastest selector-mismatch insurance there is.
- Always check `kubectl get endpoints <svc>` BEFORE curling; an
  empty list means a label/selector problem, not a network problem.
- Generate pod YAML with `k run ... --dry-run=client -o yaml`, then
  edit in the requests; never hand-type whole manifests.
