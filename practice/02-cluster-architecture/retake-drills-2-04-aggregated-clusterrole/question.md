# Drill 2-4: A ClusterRole that assembles itself

**Domain:** Cluster Architecture | **Difficulty:** Medium | **Time:** ~10 min
**Quick Reference:** [Aggregated ClusterRoles](https://kubernetes.io/docs/reference/access-authn-authz/rbac/#aggregated-clusterroles) | [Checking API access](https://kubernetes.io/docs/reference/access-authn-authz/authorization/#checking-api-access)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The monitoring team's permissions will grow over time; build them as
an AGGREGATED ClusterRole so future permission sets can be added by
label alone, with no edits to the parent.

1. ClusterRole `monitor-core`: `get`, `list` on `pods` and
   `services`; labeled `rbac.example.com/aggregate-to-monitor: "true"`
2. ClusterRole `monitor-nodes`: `get`, `list` on `nodes`; same label
3. ClusterRole `monitor-all`: write NO rules yourself; give it only
   an `aggregationRule` whose `clusterRoleSelectors` match that
   label. The control plane fills in `rules` automatically
4. ClusterRoleBinding `monitor-all-binding`: `monitor-all` to the
   Group `monitoring`
5. Prove it with impersonation and save the evidence:
   `kubectl auth can-i list nodes --as=jane --as-group=monitoring`
   into `/root/r2-4-cani.txt` (must say yes)

## Acceptance criteria

- [ ] monitor-core and monitor-nodes exist, correct verbs/resources, labeled
- [ ] monitor-all has the aggregationRule and its rules were filled in by the controller
- [ ] monitor-all-binding binds the Group monitoring
- [ ] group members can list nodes AND pods, cannot delete pods
- [ ] /root/r2-4-cani.txt holds the yes

## Hints

<details><summary>Hint 1: the aggregationRule shape</summary>
On the parent:
`aggregationRule.clusterRoleSelectors[0].matchLabels` with the label.
`rules: []` is fine to write; anything you put there is OVERWRITTEN
by the controller with the union of all matching roles' rules. Check
the result with `kubectl get clusterrole monitor-all -o yaml`: rules
appear within a second or two.
</details>

<details><summary>Hint 2: impersonating a group</summary>
`kubectl auth can-i list nodes --as=jane --as-group=monitoring`.
`--as-group` requires `--as` beside it (a group never authenticates
alone, a user carries it). Negative proof matters too:
`can-i delete pods` the same way must say no.
</details>
