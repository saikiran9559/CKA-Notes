# Exam cheatsheet

Run at exam start:

```sh
export do="--dry-run=client -o yaml"
export now="--force --grace-period=0"
alias kgp='k get pods'
alias kgn='k get nodes'
alias kd='k describe'
alias kaf='k apply -f'
alias kns='k config set-context --current --namespace'
```

`k` is already aliased to kubectl in the exam terminal. Why these
five and not twenty: kgp and kd are the two commands you run after
every single change, kaf applies every file you generate, kgn opens
every node-troubleshooting task, and kns kills the biggest silent
time-sink, retyping `-n <namespace>` on every command (run
`kns <namespace>` once per question, then stop typing -n; run `kns
default` when done). The name matches the kubens tool many people
already have in their fingers. More aliases than you can keep in
muscle memory cost time instead of saving it.

Always run the context-switch command given at the top of each
question first, THEN kns into its namespace.

### Extras worth stealing from bigger alias packs

Dotfile collections float around with 25+ kubectl aliases. Most are
dead weight under exam pressure, but three earn a slot if they are
already muscle memory for you:

```sh
alias klf='k logs --tail=200 -f'        # follow logs, capped backlog
alias kbad='k get po -A | grep -v Running'   # every not-healthy pod
alias ktp='k top pod'                   # monitoring-domain questions
```

Two warnings before importing someone else's pack:

- Alias collisions bite: many packs define `kd` as `kubectl delete`
  while others (and this cheatsheet) use it for `describe`. Pick ONE
  meaning and drill it; describing when you meant deleting is
  harmless, the reverse is not.
- Never one-keystroke a destructive command in the exam. Type
  `k delete` in full every time; the seconds it costs are insurance
  against deleting the wrong resource on a graded cluster.

## Imperative skeletons

```sh
k run <pod-name> --image=<image> $do > pod.yaml
k create deploy <deploy-name> --image=<image> --replicas=<n> $do > deploy.yaml
k expose deploy <deploy-name> --name=<svc-name> --port=<svc-port> --target-port=<container-port> $do > svc.yaml
k create cm <cm-name> --from-literal=<key>=<value> $do
k create secret generic <secret-name> --from-literal=<key>=<value> $do
```

In `expose`, the positional `<deploy-name>` is the EXISTING workload
being exposed; the new Service's name comes from `--name` (defaults
to the workload's name if omitted). The Service selector is copied
from the workload's labels automatically. Other defaults when
omitted: `--type` is ClusterIP, `--target-port` equals `--port`. In
`create deploy`, omitted `--replicas` means 1.

## Discovery instead of docs

```sh
k explain deploy.spec.strategy
k api-resources | grep -i <thing>
```

## Editing live objects

`k edit <kind> <resource-name>` updates the LIVE object in the
cluster. If a definition file exists, prefer editing the file and
`k apply -f` it: edit leaves your file stale, and that drift bites
later. Use `k edit` when there is no file or the question says
"modify the running X".

Two wrinkles:

- Many pod fields are immutable. When `k edit po` rejects the change,
  vim saved your edit to a temp file (path shown in the error, under
  /tmp); recreate with
  `k replace --force -f /tmp/kubectl-edit-<id>.yaml`.
- Deployments edit freely: changing the pod template triggers a
  rollout, no delete needed. `k set image deploy/<deploy-name>
  <container-name>=<image>` does the common case in one line.

## create vs apply vs replace

- `k create -f`: errors if the object exists.
- `k replace -f`: full swap; errors if it does NOT exist.
- `k apply -f`: create-or-update; the default choice for files. It
  stores what you applied in the
  `kubectl.kubernetes.io/last-applied-configuration` annotation and
  merges three ways (your file, the live object, the last-applied
  copy), which is how it knows a field you DELETED from the file
  should be removed live, while fields added by controllers stay.
  Mixing `create`/`edit` with later `apply` breaks that bookkeeping,
  same drift story as the editing section above.

## Investigating a resource

`k describe` first: unlike `k get -o yaml` it shows the **Events**
section at the bottom, which is where the answer usually is
(FailedScheduling, ImagePullBackOff, probe failures, mount errors):

```sh
k describe po <pod-name>         # events, container states, conditions
k get po <pod-name> -o yaml      # full spec when you need exact fields
k get po -o wide                 # node, IP, readiness at a glance
k get events --sort-by=.metadata.creationTimestamp   # cluster-wide trail
k logs <pod-name> [-c <container-name>] [--previous] # app-level story
```

`describe` for "why is it broken", `get -o yaml` for "what exactly is
configured", logs for "what did the app do".

Resource usage (needs metrics-server; if `k top` errors with
`Metrics API not available`, metrics-server is missing or broken):

```sh
k top po --sort-by=cpu            # "find the hungriest pod" tasks
k top po --sort-by=memory -A
k top po <pod-name> --containers  # per-container breakdown
k top no                          # node-level usage
```

More logs flags that answer whole questions: `--tail=<n>`,
`-l <key>=<value>` (logs across a workload's pods),
`--all-containers` (multi-container pod without naming each).

## Output filtering and formatting (free points, fiddly syntax)

Two halves of the same question type: filtering picks WHICH objects
(rows), formatting picks WHICH fields (columns).

### Filter rows

```sh
k get po -l <key>=<value>                            # by label
k get po --field-selector status.phase=Pending       # by object field
k get po -A --field-selector spec.nodeName=<node-name>   # all pods on a node
k get events --field-selector type=Warning           # only warning events
k get po -A --no-headers | grep -v Running           # text-match fallback
k get po -l <key>=<value> --no-headers | wc -l       # count questions
k get po -o jsonpath='{.items[?(@.spec.nodeName=="<node-name>")].metadata.name}'
```

Field selectors AND together with commas
(`status.phase=Running,spec.nodeName=<node-name>`); supported fields
are few (`status.phase`, `metadata.name`, `metadata.namespace`,
`spec.nodeName`, `type` on events); for anything else, grep or the
jsonpath `?(@...)` filter. Selector syntax details:
04-workloads-scheduling/01-labels-and-selectors.md.

### Format columns

"List all X with their Y, save to a file" questions want
custom-columns (a table, headers yours to name, one row per object);
jsonpath is for extracting single values. Paths start with a dot at
the object root, NO `$`:

```sh
k get po -o custom-columns="NAME:.metadata.name,PRIORITY:.spec.priorityClassName"
k get po -o custom-columns="NAME:.metadata.name,IMAGE:.spec.containers[0].image" > <file>
k get no -o jsonpath='{.items[*].status.nodeInfo.osImage}'
k get po --sort-by=.metadata.creationTimestamp
```

Modifiers that pair with both halves: `--no-headers` (when the answer
file must not contain the header row), `-A`, and `--sort-by=<path>`.
Copy column headers verbatim from the question when it dictates them.

## Shortnames: type less

Always use shortnames; over 15-20 tasks they buy real minutes.
`k api-resources` shows the SHORTNAMES column for anything missing
here:

| Short | Resource |
|---|---|
| po | pods |
| rs | replicasets |
| deploy | deployments |
| svc | services |
| ns | namespaces |
| no | nodes |
| cm | configmaps |
| sa | serviceaccounts |
| pv / pvc | persistentvolumes / claims |
| sc | storageclasses |
| ds | daemonsets |
| sts | statefulsets |
| ing | ingresses |
| netpol | networkpolicies |
| hpa | horizontalpodautoscalers |
| crd | customresourcedefinitions |

(fill in while drilling)
