# Q6: StatefulSet Pods have no DNS identity

**Domain:** Workloads / Services & Networking | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/) | [Headless Services](https://kubernetes.io/docs/concepts/services-networking/service/#headless-services) | [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (DNS lookup confirmed failing). Start your timer!`

## Task

The database team of Project Mars runs a StatefulSet `db` in
Namespace `project-mars`. Their clients connect per-replica via
`db-0.db.project-mars.svc.cluster.local`, but that name does NOT
resolve, although the Pods run fine.

1. Find out what is missing and fix it WITHOUT touching the
   StatefulSet (the per-pod DNS names above must resolve; keep
   whatever name the StatefulSet already expects)
2. Scale the StatefulSet to 3 replicas and confirm
   `db-2.db.project-mars.svc.cluster.local` resolves too

## Acceptance criteria

- [ ] The missing object is created with the exact name the StatefulSet expects
- [ ] `db-0...` and `db-2...` FQDNs resolve in-cluster
- [ ] StatefulSet at 3 ready replicas, untouched otherwise

## Hints

<details><summary>Hint 1: why pods run but DNS fails</summary>
A StatefulSet needs a HEADLESS Service (clusterIP: None) referenced
by its `spec.serviceName` for per-pod DNS. Kubernetes does NOT
validate that this Service exists; without it the pods still run,
only the stable network identity silently never appears. Check
`k -n project-mars get sts db -o jsonpath='{.spec.serviceName}'`
and compare with `k -n project-mars get svc`.
</details>

<details><summary>Hint 2: the service shape</summary>
Name = the serviceName value, `clusterIP: None`, selector matching
the pod labels, the db port. Test with a throwaway pod:
`k run tmp --image=busybox:1.36 --rm -i --restart=Never -- nslookup db-0.db.project-mars.svc.cluster.local`
</details>
