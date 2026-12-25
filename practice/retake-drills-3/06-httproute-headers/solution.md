# Drill 3-6 walkthrough: canary by header, not by weight

`solution.sh` runs the build end to end; this file explains the
route rule by rule and WHY every dictated field is there.

## The mental model first

Weighted splits randomize per REQUEST; header matching is
deterministic per CALLER, which is what staged rollouts for test
users need. Two spec rules decide correctness here:

1. Inside a rule's `matches[]`, path and headers in the SAME item
   are ANDed (one match, two conditions), exactly like NetworkPolicy
   peers. Separate items would be OR.
2. Rule precedence goes by SPECIFICITY, not YAML order: the rule
   with a header match outranks the plain path rule, so the
   catch-all cannot shadow the beta rule wherever it is written.
   Ordering cannot save wrong matches, and wrong matches cannot be
   fixed by reordering.

Filters are PER RULE: a RequestHeaderModifier attached to the beta
rule tags only beta traffic; placed on the catch-all (or on both) it
would tag main traffic too, which the verifier checks.

## Step 1: confirm the gateway answers

```bash
curl -s -H 'Host: shop.example.com' http://localhost:30080/
```

Expected: some response from the gateway (404 before the route
exists). The listener is alive; everything else is route work.

## Step 2: create the HTTPRoute

```bash
kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop
  namespace: web
spec:
  parentRefs:
  - name: edge
  hostnames:
  - "shop.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
      headers:                 # path AND header, one matches item
      - name: x-beta
        value: "yes"
    filters:
    - type: RequestHeaderModifier
      requestHeaderModifier:
        add:
        - name: x-env
          value: beta
    backendRefs:
    - name: web-beta
      port: 9898
  - matches:                   # catch-all; loses precedence to the
    - path:                    # more specific rule above by spec
        type: PathPrefix
        value: /
    backendRefs:
    - name: web-main
      port: 9898
EOF
```

Field by field:
- `parentRefs: edge` + hostname `shop.example.com`: attaches to the
  gateway in the same namespace, scoped to the host the task names.
- Beta rule: `headers` sits INSIDE the same matches item as `path`;
  header NAMES match case-insensitively, the VALUE `"yes"` is exact.
- The filter rides on the beta rule only, adding `x-env: beta`
  before forwarding, because the beta build expects it.
- Catch-all rule: bare PathPrefix `/` to `web-main:9898`. No weights
  anywhere; the header is the only switch.

## Step 3: test the default path

```bash
curl -s --max-time 5 -H 'Host: shop.example.com' http://localhost:30080/ | grep hostname
```

Expected: `"hostname": "web-main-..."`. No header = only the
catch-all matches. Give the controller a few seconds after apply.

## Step 4: test the beta header

```bash
curl -s --max-time 5 -H 'Host: shop.example.com' -H 'x-beta: yes' \
  http://localhost:30080/ | grep hostname
```

Expected: `"hostname": "web-beta-..."`. Both rules match this
request (the catch-all matches everything), but the header rule is
more SPECIFIC and wins by spec-defined precedence. If you still get
web-main here, the header condition is in its own matches item (OR)
or the value does not match exactly.

## Step 5: prove the filter fired

```bash
curl -s --max-time 5 -H 'Host: shop.example.com' -H 'x-beta: yes' \
  http://localhost:30080/headers | grep -i x-env
```

Expected: `X-Env: beta` among the headers podinfo received. The
gateway ADDED it in flight; the client never sent it. Run the same
curl without `x-beta: yes` against `/headers` and X-Env must be
absent: the filter is scoped to the beta rule only.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- Path and headers in ONE matches item = AND; the same
  dash-placement logic as NetworkPolicy `from` peers.
- HTTPRoute precedence is by specificity (more headers beats fewer),
  not YAML order; reordering rules fixes nothing.
- Filters are per rule: attach RequestHeaderModifier to exactly the
  rule whose traffic should carry the new header.
- Header names are case-insensitive, values exact; quote `"yes"` in
  YAML or it parses as a boolean.
- Test like the grader: plain curl, header curl, then the `/headers`
  echo to prove what the backend actually received.
