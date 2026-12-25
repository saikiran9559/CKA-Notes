# Drill 8 walkthrough: Render a Helm chart with custom values

`solution.sh` runs the task end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Three helm subcommands, three different jobs. `helm show values`
reads the knobs a chart exposes. `helm template` renders YAML
locally: NO cluster contact, NO release recorded. `helm install`
renders AND applies AND records a release. GitOps pipelines (the
Argo CD shape this drill copies) use template + `kubectl apply`, so
the manifests reach the cluster but Helm's release storage stays
empty. The trade-off to understand: `helm list` shows NOTHING
afterwards, so upgrades and rollbacks are yours to manage by
re-rendering and re-applying. The exam tests exactly this
distinction: render, prove a value took effect, apply by hand,
prove no release exists.

## Step 1: add the repo and refresh

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
```

Expected: `"argo" has been added to your repositories`, then an
update confirmation. Without the repo, `argo/argo-cd` resolves to
nothing; everything downstream depends on this.

## Step 2: dump the chart's default values

```bash
helm show values argo/argo-cd > /opt/course/r8/default-values.yaml
grep -n -A3 '^crds:' /opt/course/r8/default-values.yaml | head -8
```

Expected: a large YAML file, and the grep shows a `crds:` block near
the top with `install: true`. This is how you FIND the exact key
path before setting it: the task says "crds.install=false", and the
values file confirms `crds.install` is a real knob with default
true. Never guess value paths; read them.

## Step 3: render, do not install

```bash
helm template argocd argo/argo-cd \
  --namespace argocd \
  --set crds.install=false \
  > /opt/course/r8/argocd-rendered.yaml
```

Expected: silence on stderr, a big manifest stream into the file.
Reasoning about each flag: `argocd` is the release NAME (templates
embed it in object names like `argocd-server`), `argo/argo-cd` is
the chart, `--namespace argocd` makes the templates render their
namespace references correctly, and `--set crds.install=false`
flips the knob found in step 2. Crucially, `template` never touches
the cluster or Helm's release storage.

## Step 4: prove the value took effect

```bash
grep -c 'kind: CustomResourceDefinition' /opt/course/r8/argocd-rendered.yaml || echo "0 CRDs: correct"
```

Expected: grep finds nothing and the fallback prints
`0 CRDs: correct`. If CRDs appear, the `--set` was misspelled or
missing; fix the render before applying, because applying CRDs you
were told to exclude fails the task.

## Step 5: create the namespace and apply the rendered file

```bash
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f /opt/course/r8/argocd-rendered.yaml
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
```

Expected: a long list of created objects (a few warnings are
normal), then `deployment "argocd-server" successfully rolled out`.
The namespace must exist first because `helm template` does not
create it, unlike `helm install --create-namespace`. The rollout
status wait is the real acceptance signal: objects applied is not
the same as the server Deployment actually ready.

## Step 6: prove Helm never managed any of it

```bash
helm list -A | tee /opt/course/r8/helm-list.txt
```

Expected: no release named `argocd` anywhere (typically only the
header line). This is the point of the whole drill: the manifests
run in the cluster, but because `helm install` was never used,
Helm's release storage is empty. The file captures the proof.

## Step 7: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green, including "no Helm release argocd
(template+apply confirmed)".

## What to remember for the exam

- `helm template <release> <chart> -n <ns> --set k=v > file` renders
  without installing; `helm install` is the only one that records a
  release. Read the verb in the task: "render", "generate", or
  "GitOps" means template, never install.
- Find value paths with `helm show values <chart>` before using
  `--set`; a misspelled key silently does nothing.
- `helm template` creates no namespace; `kubectl create ns` first,
  then `kubectl apply -n <ns> -f file`.
- Prove a value worked by grepping the RENDERED output (here:
  zero `kind: CustomResourceDefinition`), not by trusting the flag.
- After template+apply, `helm list -A` is empty by design; that is
  the GitOps trade-off, not an error.
