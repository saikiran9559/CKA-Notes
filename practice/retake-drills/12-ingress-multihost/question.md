# Drill 12: One Ingress, two hosts, three path rules

**Domain:** Services & Networking | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/) | [Ingress path types](https://kubernetes.io/docs/concepts/services-networking/ingress/#path-types)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `project-sites` runs three Services (port 80 each):
`site-www`, `site-api` and `site-fallback`. Consolidate the routing
into ONE Ingress named `sites` (ingressClassName `nginx`):

1. Host `www.sites.example.com`, path `/` as Prefix, to `site-www`
2. Host `api.sites.example.com` with TWO rules:
   - path `/v2/status` with pathType `Exact` to `site-api`
   - path `/v2` as Prefix to `site-api`
3. Any request matching NO rule (wrong host, wrong path) must land
   on `site-fallback`: configure the Ingress defaultBackend
4. No controller is installed; you are graded on the spec

## Acceptance criteria

- [ ] One Ingress with both hosts and the three paths exactly as dictated
- [ ] `/v2/status` is pathType Exact; the other two are Prefix
- [ ] defaultBackend points at site-fallback:80

## Hints

<details><summary>Hint 1: generate, then refine</summary>
`k -n project-sites create ingress sites --class=nginx
--rule="www.sites.example.com/*=site-www:80"
--rule="api.sites.example.com/v2/status=site-api:80"
--rule="api.sites.example.com/v2*=site-api:80"
--default-backend=site-fallback:80`
In the rule syntax a trailing `*` means Prefix, none means Exact.
Check the result with `k get ingress sites -o yaml` and fix
anything the generator got wrong.
</details>

<details><summary>Hint 2: Exact vs Prefix in one line</summary>
Exact matches ONLY the literal path; Prefix matches the path and
everything below it split on `/`. Order inside a host does not
matter to the spec; controllers pick the most specific match, with
Exact beating Prefix.
</details>
