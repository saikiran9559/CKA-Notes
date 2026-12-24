# Drill 2-5: One list item or two: the NetworkPolicy AND/OR trap

**Domain:** Services & Networking | **Difficulty:** Medium | **Time:** ~12 min
**Quick Reference:** [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok); the CNI must enforce NetworkPolicy (KillerCoda kubeadm does)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `backend` runs pod `db` (label `app=db`, nginx on port 80).
Three clients exist and all can currently reach it:

- `web` in Namespace `frontend` (pod label `role=client`)
- `other` in Namespace `frontend` (pod label `role=other`)
- `web` in Namespace `intruder` (pod label `role=client`!)

Create ONE NetworkPolicy `db-allow` in Namespace `backend`:

1. applies to the `app=db` pods
2. allows ingress on TCP 80 ONLY from pods labeled `role=client`
   that are IN a namespace labeled `tier=frontend` (both conditions
   on the SAME peer; this is the whole exam trap)
3. everything else to `db` must be blocked, including the intruder
   pod that carries the right pod label in the wrong namespace
4. Do not modify the namespaces or the client pods; the only new
   object is the policy. (Namespace `frontend` already carries
   `tier=frontend`.)

## Acceptance criteria

- [ ] policy db-allow in backend selecting app=db
- [ ] frontend/web still reaches db
- [ ] frontend/other is blocked
- [ ] intruder/web is blocked (right pod label, wrong namespace)

## Hints

<details><summary>Hint 1: the YAML inch that decides it</summary>
Inside `ingress[].from`, ONE list item containing BOTH
namespaceSelector and podSelector = AND (one peer, two conditions).
TWO list items (a `-` before each selector) = OR (two peers), which
would let the intruder in. The dash placement is the entire
difference; the docs page shows both shapes side by side.
</details>

<details><summary>Hint 2: testing like the grader</summary>
`kubectl exec -n frontend web -- wget -qO- -T 3 http://<db-pod-ip>`.
Get the pod IP with `kubectl get pod db -n backend -o wide`. Allowed
= HTML; blocked = timeout after 3s. Namespace labels:
`kubectl get ns --show-labels` (frontend already has tier=frontend).
</details>
