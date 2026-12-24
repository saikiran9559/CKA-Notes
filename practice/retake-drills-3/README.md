# Retake drills, round 3: same weak domains, third wave of angles

Third pass over the weak domains from the Dec 2026 attempt. Rounds 1
and 2 (`../retake-drills/`, `../retake-drills-2/`) covered the exam's
actual shapes plus the first ring of untested angles; this set goes
one ring further. Everything runs on ONE node.

## Environments

Playground names are the exact TILE NAMES on
killercoda.com/playgrounds. Every drill here works on the
**Kubernetes** tile; the single-node scenario under "Kubernetes
Playgrounds" also works for all six.

| Drill | Domain | Untested angle |
|---|---|---|
| 01 broken-kubeconfig | Cluster Architecture | iterative kubeconfig repair: fix what each NEW error names |
| 02 failedmount-secret | Troubleshooting | ContainerCreating + FailedMount EVENT vs r1-07's ConfigError; events not logs |
| 03 evicted-ephemeral-storage | Troubleshooting | kubelet evictions from ephemeral-storage limits; emptyDir counts; tombstone pods |
| 04 rbac-resourcenames | Cluster Architecture | resourceNames least privilege; why list cannot be restricted |
| 05 service-without-selector | Services & Networking | selectorless Service + hand-made EndpointSlice (service-name label) |
| 06 httproute-headers | Services & Networking | header matching + per-rule RequestHeaderModifier; precedence by specificity |

Drill 06 needs internet (installs NGINX Gateway Fabric, same stack
as rounds 1-2). Drill 03's setup waits for a real eviction, so give
it a minute.

## Workflow per drill

```bash
cd NN-*/
bash lab.sh setup        # plants/validates the starting state
cat question.md          # solve it, clock running
bash lab.sh verify       # exit 0 = done
bash solution.sh         # only AFTER your attempt
bash lab.sh cleanup
```

## The recall table this round builds

- Pod stuck, WHERE is the answer:
  env ref missing = CreateContainerConfigError (r1-07);
  volume ref missing = ContainerCreating + FailedMount event (02);
  storage limit blown = Evicted tombstones, kubelet did it (03).
- "Only this one object" RBAC = resourceNames + get, never list (04).
- A Service is just a name: selector optional, backends can be a
  hand-written EndpointSlice (05); ExternalName is the CNAME cousin.
- Gateway routing decisions, three knobs now drilled: weights
  (gateway-api/02), allowedRoutes/ReferenceGrant for crossing
  namespaces (r1-11, r2-06), header matches + filters for canaries
  (06).
- A kubeconfig error message names its own fix; repair iteratively,
  never rewrite (01).
