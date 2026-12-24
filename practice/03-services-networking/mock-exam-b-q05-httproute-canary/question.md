# Q5: Canary release with HTTPRoute weights

**Domain:** Services & Networking | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [Traffic Splitting Guide](https://gateway-api.sigs.k8s.io/guides/traffic-splitting/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup installs the Gateway API CRDs, it needs internet.)

## Task

Project Neptune runs two versions of its web app in Namespace
`project-neptune`: Services `web-v1` and `web-v2` (both port 80).
A Gateway named `main` already exists there.

1. Create an HTTPRoute named `web-canary` in `project-neptune`:
   - attached to Gateway `main`
   - hostname `web.neptune.example.com`
   - 80% of the traffic goes to `web-v1`, 20% to `web-v2`
2. Write into `/opt/course/5/rollback.yaml` a COPY of your HTTPRoute
   manifest changed so that `web-v2` receives NO traffic at all
   while remaining listed as a backend (the documented quick
   rollback pattern). Do NOT apply it.

There is no Gateway controller installed; you are graded on the spec.

## Acceptance criteria

- [ ] HTTPRoute `web-canary` attaches to `main` with the hostname set
- [ ] One rule, two backendRefs: web-v1 and web-v2 with weights in 80/20 proportion
- [ ] `rollback.yaml` keeps both backends but gives web-v2 weight 0

## Hints

<details><summary>Hint 1: weights are proportional</summary>
Gateway API docs "traffic splitting": weight defaults to 1; the
split is weight/sum-of-weights. 80+20 and 8+2 and 4+1 all mean the
same 80%/20%. Both backendRefs live in ONE rule, otherwise you are
not splitting, you are routing.
</details>

<details><summary>Hint 2: the rollback trick</summary>
`weight: 0` means "keep the backend in the route but send zero
traffic". That is the documented way to finish a canary or roll
back instantly by editing one number.
</details>
