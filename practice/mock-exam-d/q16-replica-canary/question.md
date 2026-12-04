# Q16: Canary by replica ratio behind one Service

**Domain:** Workloads / Services & Networking | **Weight:** 5% | **Time:** ~10 min
**Quick Reference:** [Canary Deployments](https://kubernetes.io/docs/concepts/cluster-administration/manage-deployment/#canary-deployments) | [Labels and Selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Project Canary runs `web-stable` (3 replicas, nginx) behind
Service `web`, which selects ONLY `app=web`. Without a Gateway or
Ingress, roughly 25% of traffic should hit a canary build. With
plain Services the ratio comes from REPLICA COUNTS:

1. Create Deployment `web-canary`: 1 replica, image
   `httpd:2-alpine`, Pod labels `app=web` AND `track=canary`
2. Do NOT modify the Service and do NOT modify `web-stable`
3. Result: the Service balances over 4 Pods, 3 stable + 1 canary
   (~25% canary traffic)
4. Send 20 requests through the Service from a test pod and
   confirm BOTH page types appear

## Acceptance criteria

- [ ] web-canary: 1/1 ready, labels app=web + track=canary, httpd image
- [ ] Service endpoints contain all 4 Pods (3 stable + 1 canary)
- [ ] Service and web-stable untouched
- [ ] Both nginx and httpd responses observed through the Service

## Hints

<details><summary>Hint 1: why this works</summary>
The Service selects `app=web` only, so ANY pod carrying that label
joins its endpoints; `track` is extra metadata the Service ignores.
Traffic share then follows the endpoint count: 1 of 4 pods = ~25%.
Scaling the canary up or deleting it shifts the ratio without
touching the Service.
</details>

<details><summary>Hint 2: the smoke test</summary>
`k run tmp --rm -i --image=busybox:1.36 --restart=Never -- sh -c
'for i in $(seq 20); do wget -qO- -T2 web.project-canary; done'`
nginx answers "Welcome to nginx", httpd answers "It works!".
</details>
