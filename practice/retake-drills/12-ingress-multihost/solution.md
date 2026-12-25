# Drill 12 walkthrough: one Ingress, two hosts, three path rules

`solution.sh` runs the fix end to end; this file explains each step
and WHY each field of the spec is shaped the way it is.

## The mental model first

Ingress anatomy has three load-bearing parts. `rules[]` holds ONE
entry PER HOST, and each host carries its own list of paths, so
"two hosts" means two rule entries, never two Ingresses. `pathType`
decides matching: Exact hits only the literal path, Prefix hits the
path and everything below it, split on `/` segments. Controllers
pick the most specific match, Exact beating Prefix, so `/v2/status`
Exact and `/v2` Prefix can coexist under one host. Finally,
`defaultBackend` sits BESIDE `rules`, not inside any of them, and
catches every request that matches no rule, including unknown
hosts. No controller is installed here; the spec alone is graded.

## Step 1: build the single Ingress

```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: sites
  namespace: project-sites
spec:
  ingressClassName: nginx
  defaultBackend:
    service:
      name: site-fallback
      port:
        number: 80
  rules:
  - host: www.sites.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: site-www
            port:
              number: 80
  - host: api.sites.example.com
    http:
      paths:
      - path: /v2/status
        pathType: Exact            # literal match only
        backend:
          service:
            name: site-api
            port:
              number: 80
      - path: /v2
        pathType: Prefix           # /v2 and everything below
        backend:
          service:
            name: site-api
            port:
              number: 80
EOF
```

Reasoning per dictated field:

- `ingressClassName: nginx` at spec level, as the task names the
  class even though no controller runs.
- `defaultBackend.service` = site-fallback:80. This is the "any
  request matching NO rule" requirement; a catch-all `/` Prefix
  path under one host would NOT cover wrong hosts, only the
  spec-level defaultBackend does.
- First rule: host `www.sites.example.com`, one path `/` as Prefix
  to site-www:80. Prefix on `/` means everything under that host.
- Second rule: host `api.sites.example.com` with TWO paths in its
  list. `/v2/status` is Exact (hits only that literal URL) and
  `/v2` is Prefix (hits /v2, /v2/anything-else). Order in the spec
  does not matter; specificity rules at the controller do.
- Every backend uses `port.number: 80`, the long networking.k8s.io/v1
  form, not the old serviceName/servicePort shorthand.

A faster start on the exam is the generator from the hint
(`kubectl -n project-sites create ingress sites --class=nginx
--rule=... --default-backend=site-fallback:80`, trailing `*` in a
rule means Prefix, none means Exact), then inspect with
`kubectl get ingress sites -o yaml` and correct it. The applied
YAML above is the end state either way.

## Step 2: read back what the API stored

```bash
kubectl -n project-sites describe ingress sites
```

Expected: both hosts listed, `/ site-www:80` under www,
`/v2/status` and `/v2` both pointing at `site-api:80` under api,
and `Default backend: site-fallback:80`. If `/v2/status` shows as
Prefix here, the generator rule had a stray `*`; fix the pathType
with `kubectl edit`. This read-back is the moment to catch the
Exact/Prefix mix-up before the grader does.

## Step 3: prove it

```bash
bash lab.sh verify
```

Expected: all green. The verifier checks ingressClassName, the
defaultBackend pair site-fallback:80, `/` Prefix to site-www,
`/v2/status=Exact` and `/v2=Prefix` both to site-api, and that
exactly TWO host rules exist (consolidation into one Ingress was
the point).

## What to remember for the exam

- One host = one entry in `rules[]`; multiple paths nest inside
  that host's `http.paths`. Never create a second Ingress when the
  task says "one Ingress".
- `defaultBackend` is a sibling of `rules` in spec; it is the only
  way to catch requests for UNKNOWN hosts.
- Exact = literal path only; Prefix = path plus subtree split on
  `/`. When a task says "exactly this URL", that is pathType Exact.
- The `kubectl create ingress` generator is fast but check its
  output: trailing `*` in a --rule means Prefix, no `*` means
  Exact, and it is easy to get backwards.
- v1 Ingress backends are `service.name` + `service.port.number`;
  muscle memory from old examples writes the deprecated form.
