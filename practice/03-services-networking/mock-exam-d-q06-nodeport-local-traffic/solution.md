# Q6 walkthrough: NodePort with externalTrafficPolicy Local

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A NodePort Service opens the same port on EVERY node, and
`externalTrafficPolicy` decides what each node does with the traffic.
`Cluster` (the default) lets any node forward to any endpoint, which
adds a hop and SNATs the packet, so the backend sees the node's IP
instead of the real client. `Local` forwards only to endpoints ON
THAT NODE: no SNAT, client IP preserved, but any node WITHOUT a local
endpoint simply drops the traffic. The echo pod is pinned to node01,
so with `Local` only node01:30080 answers; the controlplane goes dark
on that port. That asymmetry is not a bug, it is the graded
observation of this task.

## Step 1: create the Service with a fixed nodePort

`kubectl expose` cannot pin a specific nodePort, so write the YAML
directly:

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: echo-np
  namespace: project-edge
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: echo
  ports:
  - port: 80
    targetPort: 80
    nodePort: 30080
EOF
```

Field by field:

- `type: NodePort` plus an explicit `nodePort: 30080` (valid range
  30000-32767). Omit the field and Kubernetes picks a random port,
  which fails the acceptance criteria.
- `externalTrafficPolicy: Local` is the whole point: it is the
  setting that preserves client source IPs.
- `selector: app: echo` must match the Deployment's pod labels or the
  Service has no endpoints anywhere.
- `port: 80` / `targetPort: 80` as dictated by the task.

## Step 2: give kube-proxy a moment, then test both nodes

```bash
sleep 5    # one kube-proxy sync round

echo "controlplane (expected: no answer):"
curl -s -m 3 localhost:30080 | head -1 || echo "(no answer, as expected)"
echo "node01 (expected: nginx page):"
ssh -o StrictHostKeyChecking=no node01 'curl -s -m 3 localhost:30080' | head -1
```

Expected: the controlplane curl times out (that is why the `-m 3`
timeout is there, otherwise curl hangs), while node01 returns the
nginx welcome page's first line. This is `Local` working exactly as
designed: the controlplane has no echo pod, so it drops NodePort
traffic; node01 hosts the pod, so it answers directly.

## Step 3: record the observation

The task asks for the name of the ONLY node that answers:

```bash
echo "node01" > /opt/course/6/serving-node.txt
```

Just the node name, nothing else. The grader reads this file.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: Service spec (NodePort 30080, port 80, policy
Local), node01 answers, controlplane does not, and the answer file
contains node01.

## What to remember for the exam

- `externalTrafficPolicy: Local` = no SNAT, client IP preserved, but
  only nodes with a local endpoint answer; `Cluster` = every node
  answers, extra hop, client IP lost. "Preserve source IP" in a task
  always means `Local`.
- `kubectl expose` cannot set a fixed nodePort; expose then edit
  `.spec.ports[0].nodePort`, or write the Service YAML yourself.
- nodePort range is 30000-32767; a value outside it is rejected.
- When testing NodePorts across nodes, always add a curl timeout
  (`-m 3`); a dropped port hangs forever and eats exam time.
- A node that does not answer under `Local` is expected behavior, not
  something to "fix" by changing the policy back.
