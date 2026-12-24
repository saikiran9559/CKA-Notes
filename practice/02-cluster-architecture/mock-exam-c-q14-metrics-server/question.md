# Q14: Install metrics-server and read the numbers

**Domain:** Cluster Architecture | **Weight:** 6% | **Time:** ~12 min
**Quick Reference:** [Resource metrics pipeline](https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/) | [metrics-server (GitHub)](https://github.com/kubernetes-sigs/metrics-server)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Needs internet.)

## Task

`kubectl top` fails on this cluster because no metrics pipeline is
installed. Fix that:

1. Install metrics-server from its official release manifest:
   `https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml`
2. It will NOT become Ready on this playground until you add the
   container argument `--kubelet-insecure-tls` to its Deployment
   (the kubelets here use self-signed serving certs). Do that and
   wait until the APIService `v1beta1.metrics.k8s.io` is Available.
3. Write the output of `kubectl top node` into
   `/opt/course/14/top-nodes.txt`
4. Write the names of the 2 pods with the highest MEMORY usage in
   kube-system (use kubectl top sorting) into
   `/opt/course/14/top-pods.txt`, one per line

## Acceptance criteria

- [ ] metrics-server Deployment running with --kubelet-insecure-tls
- [ ] APIService v1beta1.metrics.k8s.io Available
- [ ] `top-nodes.txt` holds real `kubectl top node` output
- [ ] `top-pods.txt` holds 2 kube-system pod names

## Hints

<details><summary>Hint 1: why it stays unready</summary>
`k -n kube-system logs deploy/metrics-server` ->
"x509: cannot validate certificate" against the kubelets. The flag
goes under `spec.template.spec.containers[0].args` of the
metrics-server Deployment (`k -n kube-system edit deploy metrics-server`).
First metrics appear ~30-60s AFTER the pod turns Ready.
</details>

<details><summary>Hint 2: the sorted pods</summary>
`k top pod -n kube-system --sort-by=memory | head -3` (header plus
top 2), take the NAME column. `k top pod --sort-by=memory --no-headers`
spares you the header arithmetic.
</details>
