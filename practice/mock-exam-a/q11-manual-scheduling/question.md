# Q11: Kill the scheduler, schedule manually, revive it

**Domain:** Troubleshooting | **Weight:** 6% | **Time:** ~12 min
**Quick Reference:** [Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/) | [Create Static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/) | [Assign Pods to Nodes (nodeName)](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#nodename)
**Playground:** 2-node REQUIRED

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

1. Temporarily stop the kube-scheduler on the controlplane, in a way
   that lets you start it again afterwards.
2. Create a single Pod named `manual-schedule` of image
   `httpd:2-alpine`, confirm it is created but NOT scheduled on any
   node.
3. Now you are the scheduler and have all its power: manually
   schedule that Pod onto node `controlplane` (do NOT add any
   tolerations to it).
4. Start the kube-scheduler again and confirm it runs by creating a
   second Pod `manual-schedule2` of image `httpd:2-alpine`; it
   should land on `node01` on its own.

## Acceptance criteria

- [ ] `manual-schedule` Running on controlplane WITHOUT a control-plane toleration
- [ ] `manual-schedule2` Running on node01, placed by the scheduler
- [ ] kube-scheduler running again in kube-system

## Hints

<details><summary>Hint 1: stopping a static pod component</summary>
kube-scheduler is a static pod from
`/etc/kubernetes/manifests/kube-scheduler.yaml`. Move the file OUT
of that directory (e.g. one level up); kubelet stops the pod. Move
it back to start it again. `watch crictl ps` shows it go and return.
</details>

<details><summary>Hint 2: what the scheduler actually does</summary>
It only sets `spec.nodeName` (via the binding API). You can do the
same: get the pending pod's YAML, add `nodeName: controlplane` under
spec, delete and re-create the pod. Note this bypasses taint checks,
which is why no toleration is needed.
</details>
