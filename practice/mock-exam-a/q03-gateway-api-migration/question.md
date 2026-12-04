# Q3: Migrate an Ingress to Gateway API

**Domain:** Services & Networking | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [HTTP Routing Guide](https://gateway-api.sigs.k8s.io/guides/http-routing/) | [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup downloads the Gateway API CRDs, it needs internet.)

## Task

The team of Project r500 wants to replace their Ingress
(`networking.k8s.io`) with a Gateway API (`gateway.networking.k8s.io`)
solution. The old Ingress is available at `/opt/course/3/ingress.yaml`.

Perform the following in Namespace `project-r500` and for the already
existing Gateway `main`:

1. Create a new HTTPRoute named `traffic-director` which replicates
   the routes of the old Ingress:
   - hostname `r500.worldique.com`
   - path `/desk` routes to Service `web-desk` on port 80
   - path `/lobby` routes to Service `web-lobby` on port 80
2. Delete the old Ingress `world-wide-web`

There is no Gateway controller installed, so the route will not get an
Accepted status. You are graded on the spec.

## Acceptance criteria

- [ ] HTTPRoute `traffic-director` exists in `project-r500` and attaches to Gateway `main`
- [ ] Hostname `r500.worldique.com` is set on the route
- [ ] `/desk` -> `web-desk:80` and `/lobby` -> `web-lobby:80`
- [ ] Ingress `world-wide-web` no longer exists

## Hints

<details><summary>Hint 1: where to start</summary>
Search the kubernetes.io docs for "HTTPRoute". Copy the basic example
and adjust `parentRefs`, `hostnames` and `rules`. Read the old Ingress
first: `cat /opt/course/3/ingress.yaml`.
</details>

<details><summary>Hint 2: structure of a rule</summary>
Each rule needs `matches.path` (type `PathPrefix`) and `backendRefs`
with name and port. One rule per path, or one rule with two matches
and one backend will NOT work since the backends differ.
</details>
