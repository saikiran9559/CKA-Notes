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
k create deploy <name> --image=<image> --replicas=<n> $do > deploy.yaml
k expose deploy <name> --port=<port> --target-port=<container-port> $do > svc.yaml
k create cm <name> --from-literal=<key>=<value> $do
k create secret generic <name> --from-literal=<key>=<value> $do
```

## Discovery instead of docs

```sh
k explain deploy.spec.strategy
k api-resources | grep -i <thing>
```

## Investigating a resource

`k describe` first: unlike `k get -o yaml` it shows the **Events**
section at the bottom, which is where the answer usually is
(FailedScheduling, ImagePullBackOff, probe failures, mount errors):

```sh
k describe po <pod>              # events, container states, conditions
k get po <pod> -o yaml           # full spec when you need exact fields
k get po -o wide                 # node, IP, readiness at a glance
k get events --sort-by=.metadata.creationTimestamp   # cluster-wide trail
k logs <pod> [-c container] [--previous]             # app-level story
```

`describe` for "why is it broken", `get -o yaml` for "what exactly is
configured", logs for "what did the app do".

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
