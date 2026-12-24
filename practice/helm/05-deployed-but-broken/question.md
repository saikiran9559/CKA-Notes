# Scenario 05: helm says deployed, the app says otherwise

**Domain:** helm | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Monitoring says the payments app is down, but the on-call engineer
reports "helm shows the release as deployed, so it must be fine".
Both are telling the truth; that is the problem.

1. List every Helm release in the cluster (all namespaces) and save
   the output to `/root/releases.txt`.
2. The affected release is `payments`. Find out why its pods are not
   running, and trace the root cause back to the VALUE it was
   installed with.
3. Fix it USING HELM so the release runs image tag `6.5.4`:
   - the custom `replicaCount: 2` must survive the fix
   - the chart must stay at version `6.5.4`
   - do NOT uninstall or reinstall the release
   - do NOT touch the deployment with kubectl (no edit / set image /
     scale); the grader checks helm's own record of the values
   - rollback cannot save you: check the history and understand why

## Acceptance criteria

- [ ] `/root/releases.txt` holds the all-namespaces release listing
- [ ] helm's values for `payments` show image tag `6.5.4` (fixed via
      helm, not kubectl)
- [ ] `replicaCount: 2` still in the release values, 2 pods Ready
- [ ] chart still `podinfo-6.5.4`, release history shows the fix as
      a NEW revision (no uninstall/reinstall)

## Hints

<details><summary>Hint 1: deployed does not mean healthy</summary>
`helm list -A` status reflects whether the LAST helm operation
succeeded, not whether pods run. Go to the pods:
`kubectl get pods -n <ns>` shows ImagePullBackOff. Then ask helm what
was supplied: `helm get values payments -n <ns>` reveals a tag that
does not exist. `helm history` shows only revision 1, so there is no
good revision to roll back to; the release was BORN broken.
</details>

<details><summary>Hint 2: the fix and its two traps</summary>
`helm upgrade payments podinfo/podinfo -n <ns> --version 6.5.4
--reuse-values --set image.tag=6.5.4`. Trap one: a plain upgrade
RESETS values, losing replicaCount (use --reuse-values or repeat
every --set). Trap two: omitting --version silently jumps the chart
to the newest version in the repo.
</details>
