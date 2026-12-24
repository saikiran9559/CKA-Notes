# Q15: Reconfigure the kubelet: maxPods on node01

**Domain:** Cluster Architecture | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Set Kubelet Parameters Via A Configuration File](https://kubernetes.io/docs/tasks/administer-cluster/kubelet-config-file/) | [KubeletConfiguration reference](https://kubernetes.io/docs/reference/config-api/kubelet-config.v1beta1/)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Capacity planning wants `node01` limited to at most 40 Pods.

1. Write node01's CURRENT pod capacity (from the Node object's
   `.status.capacity.pods`) into `/opt/course/15/old-max-pods.txt`
2. Change the kubelet configuration ON node01 so `maxPods` is 40,
   using the kubelet's config file (not CLI flags), and make it
   effective
3. node01 must be Ready afterwards and report capacity/allocatable
   of 40 pods

## Acceptance criteria

- [ ] `old-max-pods.txt` holds the previous value
- [ ] `/var/lib/kubelet/config.yaml` on node01 sets maxPods: 40
- [ ] kubelet active, node01 Ready, `.status.capacity.pods` = 40

## Hints

<details><summary>Hint 1: where kubelet config lives</summary>
kubeadm nodes run the kubelet with
`--config=/var/lib/kubelet/config.yaml` (a KubeletConfiguration
object). `maxPods` is a top-level field there; default is 110 when
unset, so you may need to ADD the line, not edit it.
</details>

<details><summary>Hint 2: making it stick</summary>
File changes need `systemctl restart kubelet` on node01 (config
file, so no daemon-reload required; that is for systemd units).
Then watch `k get node node01 -o jsonpath='{.status.capacity.pods}'`
flip to 40 within ~30s.
</details>
