# Q9: NetworkPolicy after a security incident

**Domain:** Services & Networking | **Weight:** 7% | **Time:** ~12 min
**Quick Reference:** [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (all connections open). Start your timer!`

## Task

There was a security incident where an intruder was able to access
the whole cluster from a single hacked backend Pod.

To prevent this, create a NetworkPolicy called `np-backend` in
Namespace `project-snake`. It should allow the `backend-*` Pods only
to:

- connect to `db1-*` Pods on port 1111
- connect to `db2-*` Pods on port 2222

Use the `app` Pod labels in your policy.

All Pods in the Namespace run simple HTTP servers, so you can test
connectivity with:
`k -n project-snake exec backend-0 -- wget -qO- -T 2 <POD_IP>:<PORT>`

After implementation, connections from `backend-*` Pods to `vault-*`
Pods on port 3333 should for example no longer work.

## Acceptance criteria

- [ ] NetworkPolicy `np-backend` in project-snake selecting app=backend
- [ ] backend can still reach db1 on 1111 and db2 on 2222
- [ ] backend can no longer reach vault on 3333
- [ ] backend can NOT reach db1 on 2222 (rules must pair pod and port tightly)

## Hints

<details><summary>Hint 1: start from the docs example</summary>
Docs search "network policies" -> copy the full example policy and
cut it down. You need policyTypes [Egress] and two egress rules (or
one rule with two to+ports pairs that pair correctly).
</details>

<details><summary>Hint 2: careful with to/ports pairing</summary>
Each element under `egress:` is ONE rule: its `to:` and `ports:` are
ANDed. Two separate rules (db1+1111, db2+2222) keep it tight. If you
put both pods and both ports into ONE rule, backend can reach db1 on
2222 as well, and the verifier fails you on exactly that.
</details>
