# Drill 8: Render a Helm chart with custom values (the Argo CD shape)

**Domain:** Cluster Architecture | **Difficulty:** Medium | **Time:** ~14 min
**Quick Reference:** [Using Helm](https://helm.sh/docs/intro/using_helm/) | [helm template](https://helm.sh/docs/helm/helm_template/) | [helm show values](https://helm.sh/docs/helm/helm_show_values/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok), internet required

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The platform team deploys Argo CD manifests through GitOps, so they
never run `helm install`. They render the chart and apply the YAML.
Reproduce their pipeline:

1. Add the Helm repository `argo`
   (`https://argoproj.github.io/argo-helm`) and refresh
2. Write the chart's default values to
   `/opt/course/r8/default-values.yaml` (`helm show values`)
3. RENDER (do not install) the chart `argo/argo-cd` with release
   name `argocd` for Namespace `argocd`, with the value
   `crds.install=false`, into `/opt/course/r8/argocd-rendered.yaml`
4. The rendered file must contain NO CustomResourceDefinition
   objects (that was the point of the value)
5. Create Namespace `argocd` and apply the rendered file to the
   cluster. The `argocd-server` Deployment must come up.
6. Confirm with helm that NO release named argocd exists (the
   manifests are in the cluster, Helm never managed them); write
   `helm list -A` output into `/opt/course/r8/helm-list.txt`

## Acceptance criteria

- [ ] default-values.yaml holds the chart defaults
- [ ] argocd-rendered.yaml is the template output, free of CRD objects
- [ ] argocd-server Deployment ready in Namespace argocd
- [ ] helm-list.txt proves no argocd release exists

## Hints

<details><summary>Hint 1: template vs install</summary>
`helm template <release> <chart> -n <ns> --set crds.install=false`
renders to stdout without touching the cluster or Helm's release
storage. Redirect to the file. `helm show values argo/argo-cd` dumps
the configurable defaults (handy to find the exact key path, e.g.
`crds:` block near the top).
</details>

<details><summary>Hint 2: applying rendered manifests</summary>
`k create ns argocd` then `k apply -n argocd -f argocd-rendered.yaml`.
Expect some warnings; what matters is argocd-server reaching ready:
`k -n argocd rollout status deploy argocd-server`. Because Helm
never installed anything, `helm list -A` stays empty: that is the
GitOps trade-off the question demonstrates.
</details>
