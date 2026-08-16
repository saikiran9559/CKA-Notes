# Taints and tolerations

When it shows up: "taint node X so only Y runs there", "why is this
pod Pending" (describe shows an untolerated taint), or "allow this
pod on the control plane node". Docs: Ctrl+F "taint" lands on the
Concepts page with a copyable toleration block.

## Direction, in one line

Taints live on NODES and repel pods; tolerations live on PODS and
grant permission to land, they do NOT attract. A tolerating pod can
still be scheduled anywhere else; to pin it to the tainted node, add
node affinity (or nodeName) on top.

## Commands

```sh
k taint node <node-name> <key>=<value>:<effect>       # add
k taint node <node-name> <key>=<value>:<effect>-      # remove (trailing minus)
k taint node <node-name> <key>-                       # remove all effects of key
k describe node <node-name> | grep -i taints          # inspect
```

## The three effects

| Effect | Meaning |
|---|---|
| NoSchedule | new non-tolerating pods will not be placed; running pods stay |
| PreferNoSchedule | soft version; scheduler avoids it if possible |
| NoExecute | new pods blocked AND running non-tolerating pods are EVICTED |

NoExecute tolerations can carry `tolerationSeconds`: tolerate the
taint for N seconds, then get evicted anyway (how node-failure
eviction works under the hood).

## Writing tolerations

Declarative (the only first-class way): a `tolerations` list under
pod `spec`, at the same level as `containers`. In a Deployment it
goes under `spec.template.spec`:

```yaml
spec:
  tolerations:
  - key: "<key>"
    operator: "Equal"
    value: "<value>"
    effect: "NoSchedule"
  containers:
  - name: <container-name>
    image: <image>
```

Exists variant (tolerates any value of the key; no `value` line):

```yaml
  tolerations:
  - key: "<key>"
    operator: "Exists"
    effect: "NoSchedule"
```

Imperative: there is NO `k taint`-style command for tolerations, and
no flag on run/create. The exam-speed routes:

```sh
# generate, then add the tolerations block in vim
k run <pod-name> --image=<image> $do > pod.yaml

# deployments: edit live, template change triggers a rollout
k edit deploy <deploy-name>

# one-liner when you know the JSON shape (deployments)
k patch deploy <deploy-name> --patch '{"spec":{"template":{"spec":{"tolerations":[{"key":"<key>","operator":"Equal","value":"<value>","effect":"NoSchedule"}]}}}}'
```

Odd but useful: tolerations are one of the few pod fields that CAN be
changed on a live pod, append-only (you may add tolerations to a
running pod via edit/patch, never remove them). Adding one does not
un-evict anything already gone, though.

Operators: tolerations allow ONLY `Equal` (the default when omitted)
and `Exists`. The keyword "operator" appears in three places with
different allowed sets, and mixing them up is rejected at apply:

| Where | Allowed operators |
|---|---|
| Tolerations | `Equal`, `Exists` |
| Label selectors (`matchExpressions`) | `In`, `NotIn`, `Exists`, `DoesNotExist` |
| Node affinity (`nodeSelectorTerms`) | `In`, `NotIn`, `Exists`, `DoesNotExist`, `Gt`, `Lt` |

So `operator: In` inside a toleration is invalid, and `Equal` does
not exist in matchExpressions (its equivalent is `In` with a single
value).

Gotchas:

- All four values are STRINGS; double-quote them. Unquoted YAML
  turns `value: true` into a boolean and `value: 1` into a number,
  and the apply fails with
  `cannot unmarshal bool/number into ... of type string`. Quoting
  everything is cheaper than remembering which values are at risk.
- `operator: "Exists"` needs no `value` (tolerates any value of the
  key). An Exists toleration with NO key tolerates everything.
- The toleration must match the taint's key, value, AND effect;
  matching the key alone is not enough with Equal.

## The control plane question (mock exam favorite)

Control plane nodes carry
`node-role.kubernetes.io/control-plane:NoSchedule` out of the box;
that taint is the only reason workloads avoid them. Two classic
tasks:

```sh
# allow scheduling on the control plane (single-node cluster tasks)
k taint node <node-name> node-role.kubernetes.io/control-plane:NoSchedule-

# check whether it is tainted first
k describe node <node-name> | grep -i taints
```

Or keep the taint and give one pod a toleration for it.

## Can a key repeat?

Depends on whether the field is a map or a list:

- Labels, annotations, nodeSelector, Service selector: MAPS. A key
  exists once per object; setting it again replaces the value
  (kubectl demands `--overwrite`).
- Taints: a LIST, but unique on the key+effect pair. The same key can
  exist with different values under DIFFERENT effects (up to three
  entries, one per effect); the same key+effect twice is rejected,
  `--overwrite` replaces the value instead.
- Tolerations and matchExpressions: plain lists, duplicates on the
  same key are fine (matchExpressions entries AND together).

Memory hook: maps overwrite, lists accumulate; taints are a list
wearing a map's uniqueness on key+effect.

## Diagnosing with describe

A Pending pod blocked by taints says so:
`k describe po <pod-name>` -> Events ->
`... node(s) had untolerated taint {<key>: <value>}`. That message
names the exact taint to tolerate or remove.
