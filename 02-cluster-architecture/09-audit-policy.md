# Audit policy: the apiserver's CCTV

When it shows up: "log every change to secrets at RequestResponse
level", "find who deleted X", or an apiserver that died right after
someone enabled auditing. Officially CKS-leaning, but mock exams
(including the Killercoda labs repo, mock 1) use it as the premium
edit-the-apiserver-manifest exercise. Docs: search "audit" on
kubernetes.io (Tasks > Monitoring, Logging, and Debugging >
Auditing); policy AND wiring are both copyable there.

## The two halves

Half one: a Policy file decides WHAT gets recorded and how deep.
Half two: apiserver flags + volume mounts wire it in. Points are
lost almost exclusively in half two.

## Half 1: the Policy file

```yaml
apiVersion: audit.k8s.io/v1
kind: Policy
omitStages:
- "RequestReceived"            # else every request logs twice
rules:
- level: RequestResponse       # full bodies for the sensitive stuff
  resources:
  - group: ""                  # core group is the empty string
    resources: ["secrets"]
- level: Metadata
  verbs: ["delete"]
- level: None                  # silence known noise
  users: ["system:kube-proxy"]
- level: Metadata              # catch-all LAST
```

**Rules match top-down, first match wins** (firewall semantics).
Specific rules first, catch-all last; a catch-all placed first
makes every rule below it dead code. This ordering is what the
question actually tests.

The four levels, each strictly more:

| Level | Records |
|---|---|
| None | nothing (the exclude tool) |
| Metadata | user, verb, resource, timestamp, source IP |
| Request | Metadata + request body |
| RequestResponse | both bodies; biggest logs; secrets/RBAC changes |

Rule selectors: `users`, `userGroups`, `verbs`, `resources` (each
entry takes `group` + `resources`), `namespaces`,
`nonResourceURLs`. `omitStages` drops phases; omitting
RequestReceived (log once per request, at ResponseComplete) is the
standard move.

## Half 2: wiring (where clusters get wedged)

In `/etc/kubernetes/manifests/kube-apiserver.yaml`:

```yaml
    - --audit-policy-file=/etc/kubernetes/audit/policy.yaml
    - --audit-log-path=/var/log/kubernetes/audit/audit.log
    - --audit-log-maxage=7        # days kept
    - --audit-log-maxbackup=2     # rotated files kept
    - --audit-log-maxsize=50      # MB per file before rotation
```

AND the step everyone forgets: the apiserver is a CONTAINER; both
paths must be mounted or it can neither read the policy nor write
the log:

```yaml
    volumeMounts:
    - mountPath: /etc/kubernetes/audit
      name: audit-policy
      readOnly: true
    - mountPath: /var/log/kubernetes/audit
      name: audit-logs
  volumes:
  - hostPath: {path: /etc/kubernetes/audit, type: DirectoryOrCreate}
    name: audit-policy
  - hostPath: {path: /var/log/kubernetes/audit, type: DirectoryOrCreate}
    name: audit-logs
```

Save; the kubelet restarts the apiserver; kubectl is dark for
~30-60s. That dark window is normal, not a failure.

## When it wedges

Bad policy YAML, wrong flag path, or missing mount = the apiserver
container exits at startup and kubectl STAYS dead. That is the
crictl drill ([07-crictl-node-debugging.md](07-crictl-node-debugging.md)):

```sh
crictl ps -a | grep kube-apiserver     # exited
crictl logs <id> | tail                # "loading audit policy file: ..."
# fix the manifest, kubelet retries, watch crictl ps until Running
```

## Verify + answer "who did it" questions

```sh
k create secret generic probe --from-literal=a=b     # auditable event
sudo grep probe /var/log/kubernetes/audit/audit.log | tail -1
```

One JSON object per line; the fields you grep in anger:
`user.username`, `verb`, `objectRef.resource` / `.namespace` /
`.name`, `stage`, and (Request+ levels) `requestObject`.
"Find who deleted the configmap" =
`grep '"verb":"delete"' audit.log | grep <name>`.

## Memory hook

Policy = firewall rules for recording depth (first match wins).
Wiring = flags + the two hostPath mounts. The two classic lost
points: catch-all placed first, and mounts forgotten entirely.
