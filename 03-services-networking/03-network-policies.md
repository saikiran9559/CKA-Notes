# NetworkPolicies: selectors, default deny, and the DNS trap

When it shows up: "allow only pods X to reach pods Y on port Z",
"deny all traffic in namespace N except...", or a troubleshooting
task where an app broke the moment a policy was applied. There is no
imperative command for these; it is always YAML, so keep the
skeletons below close. Docs page: search "network policies" on
kubernetes.io, the examples there are copy-paste ready.

## Ground rules

- Policies select PODS (via labels), never Services or Deployments.
- No policy selecting a pod = everything allowed. The FIRST policy
  that selects a pod flips it to default-deny for the directions
  listed in `policyTypes`, and all policies then ADD allows (they OR
  together; there is no deny rule).
- Policies are namespaced and only restrict pods in their own
  namespace; `podSelector: {}` means every pod in that namespace.
- Enforcement needs a CNI that implements policies; the exam
  clusters have one, kind/minikube by default do not.

## The skeleton

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: <name>
  namespace: <ns>
spec:
  podSelector:
    matchLabels:
      <key>: <value>        # the pods this policy applies TO
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - podSelector:          # same-namespace pods
        matchLabels:
          <key>: <value>
    ports:
    - protocol: TCP
      port: 8080
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: <ns-name>
```

## namespaceSelector selects LABELS, not names

The docs example with `key: namespace, values: [frontend, backend]`
only works if someone labeled those namespaces `namespace=frontend`
etc. Nothing does that automatically. The label that IS always there
(since 1.21, immutable) is `kubernetes.io/metadata.name: <ns-name>`;
use it whenever a question says "namespace X" and check with
`k get ns <ns-name> --show-labels` when unsure.

## AND vs OR, the rule graders test

Inside one `from`/`to` list item, selectors combine with AND; as
separate list items they OR:

```yaml
  - from:
    - namespaceSelector:      # ns AND pod must both match
        matchLabels: {team: a}
      podSelector:
        matchLabels: {app: web}
```

```yaml
  - from:
    - namespaceSelector:      # ns OR pod matching = allowed
        matchLabels: {team: a}
    - podSelector:
        matchLabels: {app: web}
```

The only difference is the `-` before `podSelector`. Also: a bare
`podSelector` in from/to means same-namespace pods only; to match
pods in other namespaces it must be ANDed with a namespaceSelector.

## Default deny patterns (memorize both)

```yaml
spec:
  podSelector: {}          # all pods in the namespace
  policyTypes: [Ingress]   # deny all ingress (no ingress rules given)
```

```yaml
spec:
  podSelector: {}
  policyTypes: [Ingress, Egress]   # deny everything both ways
```

Omitting the `ingress:`/`egress:` sections entirely = deny that
direction; `- {}` as the only rule = allow all of that direction.
That one-character-looking difference is a favorite trap.

## The DNS trap

The moment Egress is in `policyTypes`, the selected pods lose DNS
too, and every name lookup starts failing even when the allowed
destination is reachable by IP. Nearly every real egress policy
needs this rule alongside the task's own:

```yaml
  - to: []                  # or scope to kube-system's namespace
    ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
```

Symptom to recognize in troubleshooting: app broke after a policy,
`wget <ip>` works, `wget <svc-name>` hangs = DNS egress missing.

## ipBlock, the third selector

```yaml
  - to:
    - ipBlock:
        cidr: 10.0.0.0/16
        except: [10.0.1.0/24]
```

For cluster-external CIDRs. Do not use it for pod IPs; those are
ephemeral and the exam wants selectors for in-cluster traffic.

## Whose port is `port:`?

Always the DESTINATION's port, in both directions: in ingress rules
it is a port on this policy's own target pods ("allow frontend to
reach me on MY 8080"); in egress rules it is a port on the remote
peer ("allow me to reach postgres on ITS 5432"). Never the source's
port. And it is the POD's containerPort, not the Service port:
policies see pod-to-pod traffic after the Service has DNAT-ed, so a
Service 80 -> targetPort 8080 setup needs `port: 8080` here. Named
ports (`port: metrics`) resolve against the destination pod's
containerPort names.

## The everything-example (every field the API has)

Reference map, not a realistic policy; exam answers are small
fragments of this.

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: everything-policy
  namespace: shop                      # can only select pods in "shop"
spec:

  # ---- WHO this policy applies to ------------------------------------
  podSelector:                         # {} = ALL pods in shop
    matchLabels:
      app: api                         # equality AND...
    matchExpressions:                  # ...expressions, combined
    - key: tier
      operator: In                     # In | NotIn | Exists | DoesNotExist
      values: ["backend", "worker"]

  # ---- WHICH directions flip to default-deny -------------------------
  policyTypes:
  - Ingress                            # a type listed with NO rules
  - Egress                             #   below = deny all that way

  # =================== INGRESS (who may reach me) ======================
  ingress:

  # Rule 1: three peers OR-ed (separate "-" items) AND one port list.
  - from:
    - podSelector:                     # (a) pods in MY OWN namespace only
        matchLabels:
          app: frontend

    - namespaceSelector:               # (b) ALL pods in any namespace
        matchLabels:                   #     with this label
          environment: staging

    - namespaceSelector:               # (c) ns AND pod: no "-" before
        matchExpressions:              #     podSelector, so both belong
        - key: kubernetes.io/metadata.name   # to the SAME peer entry
          operator: In
          values: ["frontend", "mobile-bff"]
      podSelector:
        matchLabels:
          role: client
    ports:
    - protocol: TCP
      port: 8080                       # numeric containerPort (MINE)
    - protocol: TCP
      port: metrics                    # NAMED containerPort from pod spec
    - protocol: UDP
      port: 9000
    - protocol: SCTP                   # third and last protocol
      port: 7777

  # Rule 2: ipBlock peer (always stands alone) + port RANGE.
  - from:
    - ipBlock:
        cidr: 192.168.0.0/16
        except:                        # carve-outs inside the cidr
        - 192.168.10.0/24
        - 192.168.20.5/32
    ports:
    - protocol: TCP
      port: 30000
      endPort: 32767                   # range; both ends numeric only

  # Rule 3: no "from" at all = port 443 open to EVERYONE.
  - ports:
    - protocol: TCP
      port: 443

  # =================== EGRESS (who I may reach) ========================
  egress:

  # Rule 1: THE DNS RULE; open destination, locked to 53.
  - ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53

  # Rule 2: postgres pods in namespace "data" (AND), on ITS 5432.
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: data   # ns BY NAME via auto label
      podSelector:
        matchLabels:
          app: postgres
    ports:
    - protocol: TCP
      port: 5432

  # Rule 3: internet except private ranges; no ports = ANY port.
  - to:
    - ipBlock:
        cidr: 0.0.0.0/0
        except:
        - 10.0.0.0/8
        - 172.16.0.0/12
        - 192.168.0.0/16
```

How to read it (the grading rules):

- Across rules (`-` items under ingress/egress) everything ORs; a
  connection needs just one rule to allow it.
- Within one rule: peers OR with each other, and the peer list ANDs
  with the `ports` list.
- Within one peer entry: namespaceSelector + podSelector AND (rule
  1c); with a `-` in front of podSelector they become separate OR
  peers. One character, opposite meaning.
- Omissions allow: no `from` = all sources, no `ports` = all ports.
  A policyType with zero rules denies.
- `ipBlock` never combines with the selector types in one entry;
  `endPort` only pairs with a numeric `port`, never a named one.

## Verifying (no describe-like tester exists)

```sh
k get netpol -n <ns>                        # what applies where
k describe netpol <name> -n <ns>            # human-readable rules
k exec <client-pod> -- wget -qO- --timeout=2 <svc-name>:<port>   # live test
```

No `kubectl auth can-i` equivalent for netpols; proving a policy
works means exec-ing a client pod and trying the connection, both
the allowed path (must answer) and a denied one (must time out).
