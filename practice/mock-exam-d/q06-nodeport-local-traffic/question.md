# Q6: NodePort that only answers where the Pod lives

**Domain:** Services & Networking | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Service (NodePort)](https://kubernetes.io/docs/concepts/services-networking/service/#type-nodeport) | [Virtual IPs (External Traffic Policy)](https://kubernetes.io/docs/reference/networking/virtual-ips/#external-traffic-policy)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(If the cluster runs without kube-proxy, setup tells you to skip.)

## Task

The echo app of Project Edge must preserve real client source IPs,
which rules out the default NodePort SNAT behavior.

1. The Deployment `echo` (pinned to node01) already exists in
   Namespace `project-edge`. Expose it as Service `echo-np`:
   type NodePort, port 80, and the FIXED nodePort `30080`
2. Set `externalTrafficPolicy: Local` on the Service (that is what
   preserves client IPs)
3. Observe the consequence: test `curl localhost:30080` on BOTH
   nodes. Write the name of the ONLY node that answers into
   `/opt/course/6/serving-node.txt`

## Acceptance criteria

- [ ] echo-np: NodePort 30080, port 80, externalTrafficPolicy Local
- [ ] The NodePort answers on node01 and does NOT answer on the controlplane
- [ ] `serving-node.txt` contains node01

## Hints

<details><summary>Hint 1: fixing the nodePort</summary>
`kubectl expose` cannot set a specific nodePort; either expose then
edit `.spec.ports[0].nodePort`, or write the Service YAML directly
with `nodePort: 30080` (valid range 30000-32767).
</details>

<details><summary>Hint 2: why one node goes dark</summary>
With `externalTrafficPolicy: Local`, a node only forwards NodePort
traffic to Pods ON ITSELF (no extra hop, no SNAT, client IP kept).
Nodes without a local endpoint drop the traffic. The echo pod is
pinned to node01, so only node01:30080 answers. Test the other
node with ssh: `ssh node01 curl -s localhost:30080`.
</details>
