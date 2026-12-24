# Q7: Helm release lifecycle: install, upgrade, rollback

**Domain:** Cluster Architecture | **Weight:** 7% | **Time:** ~12 min
**Quick Reference:** [Using Helm](https://helm.sh/docs/intro/using_helm/) | [helm rollback](https://helm.sh/docs/helm/helm_rollback/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Needs internet for the chart repo. Helm is preinstalled on the
KillerCoda playground; if not: `snap install helm --classic` or the
install script from helm.sh.)

## Task

Operate the lifecycle of a Helm release in Namespace `project-helm`:

1. Add the chart repository `podinfo`
   (`https://stefanprodan.github.io/podinfo`) and refresh indexes
2. Install chart `podinfo/podinfo` as release `web-podinfo` in
   `project-helm`, chart version `6.7.0`, with value
   `replicaCount=2`
3. Upgrade the release to chart version `6.7.1` keeping
   `replicaCount=2` (values must not be lost)
4. The upgrade turns out to be unwanted: roll the release back to
   revision 1
5. Write the output of `helm history` for the release into
   `/opt/course/7/history.txt`

## Acceptance criteria

- [ ] Release `web-podinfo` deployed in project-helm with chart podinfo-6.7.0 after the rollback
- [ ] replicaCount value still effective (2 ready replicas)
- [ ] Release history shows at least 3 revisions (install, upgrade, rollback)
- [ ] `/opt/course/7/history.txt` holds the history output

## Hints

<details><summary>Hint 1: the command set</summary>
`helm repo add podinfo <url>` + `helm repo update`;
`helm -n project-helm install web-podinfo podinfo/podinfo --version 6.7.0 --set replicaCount=2`;
`helm -n project-helm upgrade web-podinfo podinfo/podinfo --version 6.7.1 --reuse-values`;
`helm -n project-helm rollback web-podinfo 1`.
</details>

<details><summary>Hint 2: values lost on upgrade?</summary>
A plain `helm upgrade` without `--reuse-values` (or re-passing
`--set`) resets custom values to chart defaults; that is the classic
trap in step 3. Check with `helm -n project-helm get values web-podinfo`.
</details>
