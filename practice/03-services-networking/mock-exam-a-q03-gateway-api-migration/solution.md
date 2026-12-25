# Q03 walkthrough: migrate an Ingress to Gateway API

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Gateway API splits what Ingress crammed into one object: the Gateway
(owned by cluster admins, defines listeners) and the HTTPRoute (owned
by app teams, defines hostnames, paths and backends). Migrating an
Ingress therefore means: keep the existing Gateway, write one
HTTPRoute that reproduces the Ingress host and path rules, attach it
via `parentRefs`, then delete the Ingress. The structural trap: an
Ingress path maps to a service, so when two paths hit DIFFERENT
services you need two separate rules in the HTTPRoute. One rule with
two matches shares ONE backendRefs list and would send both paths to
the same service.

## Step 1: read what must be replicated

```bash
cat /opt/course/3/ingress.yaml
kubectl get gateway -n project-r500
```

Expected: the Ingress `world-wide-web` with host `r500.worldique.com`
and two paths, `/desk` -> `web-desk:80` and `/lobby` -> `web-lobby:80`;
and a Gateway named `main` in the namespace. Now you know the three
things the HTTPRoute needs: the parent (`main`), the hostname, and
two path-to-backend pairs.

## Step 2: create the HTTPRoute

Docs search "HTTPRoute", copy the basic example, adjust. The finished
object:

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: traffic-director
  namespace: project-r500
spec:
  parentRefs:
  - name: main                       # the existing Gateway
  hostnames:
  - "r500.worldique.com"             # from the old Ingress rule host
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /desk
    backendRefs:
    - name: web-desk
      port: 80
  - matches:
    - path:
        type: PathPrefix
        value: /lobby
    backendRefs:
    - name: web-lobby
      port: 80
EOF
```

Field by field:

- `parentRefs.name: main` attaches the route to the Gateway the task
  names; without it the route hangs in the namespace doing nothing.
- `hostnames` replaces the Ingress `host:` field; it is a list.
- TWO rules, because the backends differ. Each rule pairs its own
  `matches` (PathPrefix, like the Ingress `pathType: Prefix`) with its
  own `backendRefs`.
- `port: 80` sits inside each backendRef; Ingress nested it under
  `service.port.number`, HTTPRoute flattens it.

Expected: `httproute.gateway.networking.k8s.io/traffic-director
created`. No controller is installed, so the route will NOT get an
Accepted status; the grader scores the spec, not the status.

## Step 3: delete the old Ingress

```bash
kubectl delete ingress world-wide-web -n project-r500
```

Expected: `ingress.networking.k8s.io "world-wide-web" deleted`. The
task says replace, and the grader checks the Ingress is gone;
forgetting this loses points even with a perfect route.

## Step 4: inspect the result

```bash
kubectl get httproute -n project-r500
```

Expected: `traffic-director` listed with hostname
`r500.worldique.com`. For a deeper self-check,
`kubectl get httproute traffic-director -n project-r500 -o yaml` and
compare rules against the Ingress you cat'ed in step 1.

## Step 5: prove it

```bash
bash lab.sh verify
```

Checks: route exists and parents to `main`, hostname set, `/desk` ->
`web-desk:80`, `/lobby` -> `web-lobby:80`, Ingress gone.

## What to remember for the exam

- Migration recipe: cat the old Ingress, note host + each path ->
  service:port pair, map host to `hostnames`, each pair to its OWN
  rule with `matches` + `backendRefs`, attach with `parentRefs`.
- Different backends means different rules; two matches sharing one
  backendRefs list silently misroutes one path.
- `apiVersion: gateway.networking.k8s.io/v1`, and `pathType: Prefix`
  becomes `path.type: PathPrefix`.
- No Gateway controller installed is fine for spec-graded tasks; do
  not burn time waiting for an Accepted condition.
- Delete the replaced Ingress; "replace" tasks grade the removal too.
