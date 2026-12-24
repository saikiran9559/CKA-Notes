# Retake drills, round 2: same weak domains, untested angles

Second pass over the three lowest-scoring domains from the Dec 2026
attempt (Troubleshooting, Cluster Architecture, Services &
Networking). Round 1 (`../retake-drills/`) covered the shapes that
actually appeared; this set hits failure modes and build shapes
round 1 did NOT touch, so coverage widens instead of repeating.

## Environments

Playground names are the exact TILE NAMES on
killercoda.com/playgrounds. Only drill 02 needs two nodes.

| Drill | Playground tile | Domain | Untested angle |
|---|---|---|---|
| 01 namespace-stuck-terminating | Kubernetes (1-node ok) | Troubleshooting | finalizers: why Terminating hangs, fixing the resource not the namespace |
| 02 node-wrong-dns | **Kubernetes** (2-node REQUIRED) | Troubleshooting | kubelet clusterDNS drift on ONE node; resolv.conf is set at pod creation |
| 03 apiserver-admission-flag | Kubernetes (1-node ok) | Cluster Architecture | editing the apiserver static pod safely, crictl while kubectl is dark |
| 04 aggregated-clusterrole | Kubernetes (1-node ok) | Cluster Architecture | aggregationRule: label-assembled ClusterRoles, controller overwrites rules |
| 05 netpol-and-vs-or | Kubernetes (1-node ok) | Services & Networking | one from-item vs two: AND/OR selector trap, graded functionally |
| 06 gateway-allowedroutes | Kubernetes (1-node ok) | Services & Networking | cross-ns route ATTACHMENT (listener allowedRoutes), drill 11 mirrored |

Drills 03 and 06 need internet (06 installs NGINX Gateway Fabric,
same stack as round 1 drill 11). Drill 05 needs a CNI that enforces
NetworkPolicy; the KillerCoda kubeadm tiles do.

## Workflow per drill

```bash
cd NN-*/
bash lab.sh setup        # plants/validates the starting state
cat question.md          # solve it, clock running
bash lab.sh verify       # exit 0 = done
bash solution.sh         # only AFTER your attempt
bash lab.sh cleanup
```

## The pairings worth noticing

- 06 vs round-1 11: the SAME cross-namespace lesson in both
  directions. Route->gateway = listener `allowedRoutes` (gateway's
  consent); route->backend = ReferenceGrant (target namespace's
  consent). If you can state which knob a question needs, both are
  easy points.
- 02 vs round-1 13: both are "one node misbehaves, cluster looks
  healthy". 13 was kube-proxy (Services die), 02 is kubelet DNS
  config (resolution dies). Diagnosis starts the same way: compare a
  broken pod against the same test on another node.
- 01 and 03 both train staying calm while kubectl misleads you:
  Terminating that never ends, an apiserver that goes dark
  mid-edit. Know the next tool down (finalizer list, crictl).
