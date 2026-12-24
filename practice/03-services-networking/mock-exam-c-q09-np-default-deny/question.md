# Q9: Default-deny ingress, then open a corridor between namespaces

**Domain:** Services & Networking | **Weight:** 7% | **Time:** ~12 min
**Quick Reference:** [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/) | [Default deny all ingress traffic](https://kubernetes.io/docs/concepts/services-networking/network-policies/#default-deny-all-ingress-traffic)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (all connections open). Start your timer!`

## Task

The API of Project Api (Namespace `project-api`, Pods labeled
`app=api` serving port 80 behind Service `api`) is currently
reachable from EVERY namespace. Compliance requires:

1. Create a NetworkPolicy `default-deny-ingress` in `project-api`
   that denies ALL ingress to ALL Pods of that namespace
2. Create a NetworkPolicy `allow-consumers` in `project-api` that
   allows ingress to the `app=api` Pods ONLY from Pods in
   namespaces labeled `purpose=consumer`, and only on TCP port 80
3. Do not touch any other namespace's policies. Namespace
   `project-consumer` is already labeled `purpose=consumer`; the
   `default` namespace is not.

Afterwards: a Pod in `project-consumer` can still reach the api,
a Pod in `default` cannot.

## Acceptance criteria

- [ ] `default-deny-ingress`: empty podSelector, policyTypes [Ingress], no rules
- [ ] `allow-consumers`: selects app=api, from namespaceSelector purpose=consumer, port 80
- [ ] Live test: consumer namespace reaches api, default namespace is blocked

## Hints

<details><summary>Hint 1: the deny-all shape</summary>
Docs search "network policies" has it verbatim: `podSelector: {}`
plus `policyTypes: [Ingress]` and NOTHING else. Policies are
additive: the second policy opens the corridor through the first.
</details>

<details><summary>Hint 2: namespaceSelector pitfalls</summary>
`from: - namespaceSelector: matchLabels: purpose: consumer` selects
NAMESPACES by label, not pods. A `podSelector` in the same list
item would AND with it; a separate list item would OR. Check the
namespace labels with `k get ns --show-labels`.
</details>
