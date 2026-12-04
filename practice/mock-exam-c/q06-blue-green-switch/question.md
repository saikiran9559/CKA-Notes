# Q6: Blue-green cutover by Service selector

**Domain:** Workloads / Services & Networking | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Service](https://kubernetes.io/docs/concepts/services-networking/service/) | [Labels and Selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `project-colors` serves version "blue" today: Deployment
`web-blue` (nginx) behind Service `web` (selects
`app=web, version: blue`). Marketing wants the new version live
with instant rollback capability, so do a blue-green cutover, NOT a
rolling update:

1. Create Deployment `web-green`: 2 replicas, image
   `httpd:2-alpine`, labels `app=web` and `version: green` (on the
   Pods)
2. Wait until green is fully ready BEFORE touching the Service
3. Cut over: switch Service `web` to select the green Pods.
   Requests through the Service must now return the httpd page
   ("It works!") instead of the nginx page.
4. Keep `web-blue` running untouched for instant rollback

## Acceptance criteria

- [ ] web-green 2/2 ready with the dictated labels and image
- [ ] Service selector switched to version green; endpoints = green Pod IPs only
- [ ] Response through the Service comes from httpd
- [ ] web-blue still running with its 2 replicas

## Hints

<details><summary>Hint 1: why green must be ready first</summary>
The selector switch is instant and atomic for new connections: if
green were not ready, the Service would have ZERO endpoints and you
would serve errors. That ordering discipline IS the blue-green
pattern.
</details>

<details><summary>Hint 2: the switch itself</summary>
`k -n project-colors patch svc web -p '{"spec":{"selector":{"app":"web","version":"green"}}}'`
then compare `k get endpoints web` against
`k get pods -l version=green -o wide`. Test from a pod:
`k run tmp --rm -i --image=busybox:1.36 --restart=Never -- wget -qO- web.project-colors`.
</details>
