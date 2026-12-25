# Q9 walkthrough: default-deny ingress plus one corridor

`solution.sh` runs the fix end to end; this file explains each step
and WHY two small policies beat one clever one.

## The mental model first

NetworkPolicies are ADDITIVE allow-lists. A pod with no policy
selecting it accepts everything; as soon as ANY ingress policy
selects it, only traffic matched by SOME policy's rules gets in.
That gives the compliance pattern its two-policy shape: policy one
selects every pod and allows nothing (deny all ingress), policy two
opens exactly one corridor through it. Deny rules do not exist; you
never "block" traffic, you only stop allowing it. The other core
fact: `namespaceSelector` matches labels ON THE NAMESPACE OBJECT,
not on pods, so check `kubectl get ns --show-labels` before writing
it. DNS from the clients keeps working throughout, because only
ingress INTO project-api is filtered, not the clients' egress.

## Step 1: check the namespace labels first

```bash
kubectl get ns --show-labels
```

Expected: `project-consumer` carries `purpose=consumer`, `default`
does not. This label is the entire access-control key of policy two;
if it did not exist you would have to label the namespace, but here
the task says it is already set and other namespaces must not be
touched.

## Step 2: apply both policies

```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: project-api
spec:
  podSelector: {}              # all pods in the namespace
  policyTypes:
  - Ingress                    # and no ingress rules = deny all
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-consumers
  namespace: project-api
spec:
  podSelector:
    matchLabels:
      app: api
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:       # ONE list item: namespaces with this label
        matchLabels:
          purpose: consumer
    ports:
    - protocol: TCP
      port: 80
EOF
```

Reasoning per field:

- `podSelector: {}` in the deny policy: empty selector means ALL
  pods in `project-api`. Combined with `policyTypes: [Ingress]` and
  NO `ingress:` section, every pod is selected and nothing is
  allowed: deny all. This exact shape is in the docs under "Default
  deny all ingress traffic".
- `allow-consumers` selects only `app=api` pods; the corridor does
  not need to cover anything else in the namespace.
- The `from` entry is ONE list item containing only a
  `namespaceSelector`: any pod in a namespace labeled
  `purpose=consumer`. Adding a `podSelector` inside the SAME item
  would AND the two (pods with that label in those namespaces);
  writing it as a SEPARATE `-` item would OR them (those pods
  anywhere, or anything in those namespaces). The task wants all
  pods of consumer namespaces, so namespaceSelector alone is right.
- `ports: TCP 80`: the corridor is port-scoped too; any other port
  stays denied by policy one.

## Step 3: live test from both sides

```bash
echo "allowed (consumer):"
kubectl -n project-consumer exec consumer-client -- wget -qO- -T 2 api.project-api | head -1 || true
echo "blocked (default, times out):"
kubectl -n default exec outsider-client -- wget -qO- -T 2 api.project-api || true
```

Expected: the consumer client prints the first line of the api
response; the default-namespace client hangs for the 2s timeout and
fails. Note the failure mode: a TIMEOUT, not "connection refused".
NetworkPolicy drops packets silently; refused would point at the app
or Service instead. DNS resolution of `api.project-api` succeeds for
both clients, which proves the policy filters data traffic, not name
lookups.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: deny policy shape, corridor policy shape, consumer
reachable, outsider blocked.

## What to remember for the exam

- Default deny ingress is always the same 6 lines: empty
  `podSelector`, `policyTypes: [Ingress]`, no rules. Copy it from
  the docs, do not improvise.
- Policies are additive allow-lists; to "block except X" you write a
  deny-all plus an allow-X policy, never a deny rule.
- `namespaceSelector` reads labels on the Namespace object; verify
  with `kubectl get ns --show-labels` before trusting a label name.
- Same `from` item = AND of namespaceSelector and podSelector;
  separate items = OR. Indentation of that one `-` changes the whole
  meaning.
- A NetworkPolicy block looks like a timeout, not a refusal; use
  that to tell policy problems from Service or app problems.
