# Retake drills: close the gaps from the Dec 2026 attempt

Targeted practice built from the exam result (57%, pass 66%).
Drills 01-04 cover the three question types left unattempted (worth
more than the missing 9%). Drills 05-14 go deep on the three
lowest-scoring domains from the result email: Troubleshooting,
Cluster Architecture, Services & Networking, plus the
Ingress-to-Gateway TLS conversion that went wrong in the attempt.

## Environments: READ THIS FIRST

Playground names below are the exact TILE NAMES on
killercoda.com/playgrounds:

- **Ubuntu 24.04**: plain VM, NO Kubernetes. Only for drills 01+02.
  If a drill errors with "kubectl not found", you are on this tile
  by mistake.
- **Kubernetes**: two-node kubeadm cluster (controlplane + node01).
  Works for ALL drills from 03 on; required where marked 2-node.
- **Kubernetes Playgrounds -> single node**: enough for the drills
  NOT marked 2-node, if the Kubernetes tile is busy.

| Drill | Playground tile | Topic |
|---|---|---|
| 01 deb-cri-setup | **Ubuntu 24.04** | .deb install + containerd/CRI config |
| 02 kubeadm-init | **Ubuntu 24.04**, same VM after 01 | kubeadm init bootstrap |
| 03 rejoin-worker | **Kubernetes** (2-node REQUIRED) | token + kubeadm join |
| 04 cert-manager-resources | Kubernetes (1-node ok) | operator CRD inventory + Certificate |
| 05 etcd-root-cause | Kubernetes (1-node ok) | chained failure: etcd kills the apiserver |
| 06 oomkilled | Kubernetes (1-node ok) | exit 137, lastState, right-size memory |
| 07 container-config-error | Kubernetes (1-node ok) | missing ConfigMap reference |
| 08 helm-template-values | Kubernetes (1-node ok) | helm template + values (Argo CD shape) |
| 09 group-rbac-impersonation | Kubernetes (1-node ok) | Group subjects + auth can-i --as-group |
| 10 static-pod-worker | **Kubernetes** (2-node REQUIRED) | staticPodPath on node01, mirror pods |
| 11 referencegrant-cross-ns | Kubernetes (1-node ok) | HTTPRoute backend in another namespace |
| 12 ingress-multihost | Kubernetes (1-node ok) | hosts, pathTypes, defaultBackend |
| 13 kube-proxy-down | **Kubernetes** (2-node REQUIRED) | Services dead, Pods fine; ds rollback |
| 14 ingress-to-gateway-tls | Kubernetes (1-node ok) | convert Ingress WITH TLS to Gateway+Route |

Drills 01+02 are ONE session on the Ubuntu 24.04 tile: do 01,
verify, then 02 on the same machine; 02's setup resets the cluster
so the pair is repeatable. Drills 04, 08, 11, 14 pull CRDs/images
from the internet; all KillerCoda tiles have egress.

## Workflow per drill

```bash
cd NN-*/
bash lab.sh setup        # plants/validates the starting state
cat question.md          # solve it, clock running
bash lab.sh verify       # exit 0 = done
bash solution.sh         # only AFTER your attempt
bash lab.sh cleanup
```

## Domain map (vs the result email)

- **Troubleshooting** (lowest): 05, 06, 07, 13 here; then rerun
  mock exams C and D, their troubleshooting blocks are heaviest.
- **Cluster Architecture**: 01, 02, 03, 04, 08, 09, 10.
- **Services & Networking**: 11, 12, 13, 14; note 14 is the exact
  shape that failed in the attempt: certificates attach to the
  GATEWAY LISTENER (tls.certificateRefs), never to the HTTPRoute.

## Retake notes

- Claim the retake in the portal BEFORE 2026-12-25.
- Suggested order: 01+02 (Ubuntu session), then 14 and 11 (the
  Gateway gaps), then 05/13 (hard troubleshooting), then the rest,
  then full mock exams C and D under exam timing.
- Tactics: bootstrap/install questions score partial credit per
  step, so never skip them; for Gateway TLS always start from the
  Gateway listener, not the route.
