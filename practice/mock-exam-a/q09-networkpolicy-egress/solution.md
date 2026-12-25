# Q09 walkthrough: egress NetworkPolicy with tight pod-port pairing

`solution.sh` runs the fix end to end; this file explains each step
and WHY each dictated field is there.

## The mental model first

A NetworkPolicy selects Pods with `podSelector` and, once
`policyTypes: [Egress]` is set, DENIES all egress from those Pods
except what the `egress:` rules allow. The structural point this task
tests: each list element under `egress:` is ONE rule whose `to:` and
`ports:` are ANDed together, while separate rules are ORed. So two
rules (db1 AND 1111, db2 AND 2222) pair each database with its own
port. Merging both targets and both ports into one rule would also
allow backend to reach db1 on 2222, and the verifier fails exactly
that cross-connection.

## Step 1: confirm labels and the open state

```bash
kubectl -n project-snake get pods --show-labels -o wide
```

Expected: `backend-*` with `app=backend`, `db1-*` with `app=db1`,
`db2-*` with `app=db2`, `vault-*` with `app=vault`, plus their Pod
IPs. The task says to use the `app` labels, so read them instead of
guessing. Optionally wget from backend-0 to each IP:port now to see
everything open before the policy lands.

## Step 2: write the policy, two tightly paired rules

Docs search "network policies", copy the full example, trim to egress:

```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: np-backend
  namespace: project-snake
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
  - Egress
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: db1
    ports:
    - protocol: TCP
      port: 1111
  - to:
    - podSelector:
        matchLabels:
          app: db2
    ports:
    - protocol: TCP
      port: 2222
EOF
```

Reasoning about each dictated field:

- `podSelector: app=backend` makes the policy apply to the backend
  Pods, the ones that were hacked.
- `policyTypes: [Egress]` activates the default-deny for outbound
  traffic; without it the egress rules are never evaluated and nothing
  is blocked. Ingress to backend stays untouched.
- TWO egress rules, each pairing one target with one port. Rule 1
  allows db1 only on 1111; rule 2 allows db2 only on 2222. Everything
  else, including vault:3333 and db1:2222, is denied.
- No DNS rule is needed because the tests use Pod IPs directly; if the
  app resolved names you would also open TCP/UDP 53.

Expected: `networkpolicy.networking.k8s.io/np-backend created`.

## Step 3: test allowed and blocked paths

```bash
DB1=$(kubectl get pod db1-0 -n project-snake -o jsonpath='{.status.podIP}')
VAULT=$(kubectl get pod vault-0 -n project-snake -o jsonpath='{.status.podIP}')
kubectl -n project-snake exec backend-0 -- wget -qO- -T 2 "$DB1:1111"
kubectl -n project-snake exec backend-0 -- wget -qO- -T 2 "$VAULT:3333"
```

Expected: the first wget prints the db1 server response; the second
times out after 2 seconds. If vault still answers, check
`policyTypes` includes Egress. Also worth testing: `$DB1:2222` must
time out too; if it answers, you merged the rules into one.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: policy exists selecting app=backend, db1:1111 and
db2:2222 reachable, vault:3333 blocked, db1:2222 blocked.

## What to remember for the exam

- Inside one egress/ingress rule, `to:`/`from:` and `ports:` are
  ANDed; separate rules are ORed. Tight pairing means SEPARATE rules
  per target-port pair.
- `policyTypes` is the switch: listing Egress turns on default-deny
  for egress on the selected Pods; forgetting it means the policy
  allows everything.
- Always `get pods --show-labels` first and build selectors from what
  is actually there.
- Test both directions of the requirement: the allowed paths AND at
  least one path that must now fail, including the cross pair
  (db1 on db2's port).
- If Pods connect by DNS name rather than IP, remember an egress rule
  for port 53 or lookups fail before the real connection is tried.
