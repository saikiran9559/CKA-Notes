# Retake drills: close the gaps from the Dec 2026 attempt

Targeted practice built from the exam result (57%, pass 66%).
Drills 01-04 cover the three question types left unattempted (worth
more than the missing 9%). Drills 05-14 go deep on the three
lowest-scoring domains from the result email: Troubleshooting,
Cluster Architecture, Services & Networking, plus the
Ingress-to-Gateway TLS conversion that went wrong in the attempt.

## Environments: READ THIS FIRST

| Drill | Playground | Topic |
|---|---|---|
| 01 deb-cri-setup | **Ubuntu** (plain VM) | .deb install + containerd/CRI config |
| 02 kubeadm-init | **Ubuntu**, after 01 | kubeadm init bootstrap |
| 03 rejoin-worker | kubeadm **2-node** | token + kubeadm join |
| 04 cert-manager-resources | kubeadm | operator CRD inventory + Certificate |
| 05 etcd-root-cause | kubeadm | chained failure: etcd kills the apiserver |
| 06 oomkilled | kubeadm | exit 137, lastState, right-size memory |
| 07 container-config-error | kubeadm | missing ConfigMap reference |
| 08 helm-template-values | kubeadm | helm template + values (Argo CD shape) |
| 09 group-rbac-impersonation | kubeadm | Group subjects + auth can-i --as-group |
| 10 static-pod-worker | kubeadm **2-node** | staticPodPath on node01, mirror pods |
| 11 referencegrant-cross-ns | kubeadm | HTTPRoute backend in another namespace |
| 12 ingress-multihost | kubeadm | hosts, pathTypes, defaultBackend |
| 13 kube-proxy-down | kubeadm **2-node** | Services dead, Pods fine; ds rollback |
| 14 ingress-to-gateway-tls | kubeadm | convert Ingress WITH TLS to Gateway+Route |

Drills 01+02 are ONE session on the plain Ubuntu playground
(killercoda.com/playgrounds -> Ubuntu): do 01, verify, then 02 on
the same machine; 02's setup resets the cluster so the pair is
repeatable. Everything else runs on the usual kubeadm playground.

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
