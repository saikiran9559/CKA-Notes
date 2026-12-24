# Q10: Static Pod plus NodePort Service

**Domain:** Cluster Architecture | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Create Static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/) | [Service](https://kubernetes.io/docs/concepts/services-networking/service/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

1. Create a Static Pod named `my-static-pod` in Namespace `default`
   on the controlplane node. It should be of image `nginx:1-alpine`
   and have resource requests for 10m CPU and 20Mi memory.
2. Create a NodePort Service named `static-pod-service` which
   exposes that static Pod on port 80.

For verification check that the Service has one Endpoint and that
the Pod answers, for example with
`curl localhost:<NODE_PORT>` on the controlplane.

## Acceptance criteria

- [ ] Pod `my-static-pod-controlplane` running in default, image nginx:1-alpine
- [ ] Requests cpu 10m / memory 20Mi
- [ ] Service `static-pod-service` is NodePort on port 80 with 1 endpoint
- [ ] HTTP answer via the NodePort

## Hints

<details><summary>Hint 1: what makes a pod static</summary>
A manifest file in `/etc/kubernetes/manifests/` on the node; kubelet
creates the pod directly. Generate it with
`k run my-static-pod --image=nginx:1-alpine --dry-run=client -o yaml`
and write the file there. The API shows it with the node-name suffix.
</details>

<details><summary>Hint 2: the Service finds no endpoint</summary>
Services select by label. Your static pod needs a label (k run gave
it `run: my-static-pod`) and the Service selector must match it:
`k expose pod my-static-pod-controlplane --name static-pod-service --type=NodePort --port 80`
also works and copies the labels for you.
</details>
