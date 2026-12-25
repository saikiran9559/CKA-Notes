# Exam cheatsheet

Run at exam start:

```sh
export do="--dry-run=client -o yaml"
export now="--force --grace-period=0"
alias kgp='k get pods'
alias kg='k get'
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

## Is this connection allowed? (NetworkPolicy testing)

Test from a pod that has the identity the policy talks about: the
right LABELS and the right NAMESPACE. Testing from a random pod
proves nothing.

```sh
# target IP (test pod IP first; it skips DNS and Service variables)
k get po <target> -n <ns> -o wide

# from an existing pod
k exec -n <src-ns> <src-pod> -- wget -qO- -T 3 http://<ip>:<port>

# no suitable pod? create a throwaway WITH the labels that matter
k run test --rm -it -n <src-ns> --image=busybox:1.36 \
  --labels=role=client -- wget -qO- -T 3 http://<ip>:<port>

# non-HTTP ports: nc instead of wget
k exec -n <src-ns> <src-pod> -- nc -zv -w 3 <ip> <port>
```

Reading the result is the whole skill:

| Result | Meaning |
|---|---|
| response / connected | allowed |
| TIMEOUT after 3s | blocked: netpol (or wrong IP) drops packets |
| connection REFUSED | reached the pod, nothing listens: netpol is NOT the problem |

Then test the matrix, not one case: one source that SHOULD pass and
one that SHOULD be blocked. A policy that passes both is proven; a
policy that only passes the allow case may just be allowing everyone.

If testing via the Service name instead of pod IP, use the FULL FQDN
(`svc.ns.svc.cluster.local`); busybox nslookup/wget do not walk
search domains, and a default-deny policy also blocks DNS unless
egress to kube-dns (UDP/TCP 53) is allowed, so name resolution can
fail for a reason that has nothing to do with your ingress rule.

## Node NotReady: the ssh drill

`k describe no <node-name>` first, read Conditions. `Ready: Unknown`
("Kubelet stopped posting node status") = kubelet silent, the problem
is ON the node; `Ready: False` + a named reason (disk/PID pressure) =
kubelet alive and the reason IS the fix. When silent, ssh in:

```sh
systemctl status kubelet            # dead? crashing? running?
sudo systemctl start kubelet        # if inactive (dead)
sudo systemctl enable kubelet       # survive reboot; graders check
journalctl -u kubelet --no-pager | tail -50   # if crashing: last error before each restart
```

Crash-loop signatures in the journal and where the planted typo is:

- "failed to load Kubelet config" / bad CA path ->
  `/var/lib/kubelet/config.yaml`
- "dial tcp ... connection refused" to apiserver -> wrong server/port
  in `/etc/kubernetes/kubelet.conf`
- cert date errors -> `openssl x509 -in <cert> -noout -dates`

`systemctl daemon-reload` only if you edited the systemd unit or its
drop-ins, not for kubelet yaml changes. Verify from the control
plane after: `k get no` (Ready in ~10-30s), then the workload pods.

## Certificates: reading and expiry

```sh
openssl x509 -noout -text -in /etc/kubernetes/pki/apiserver.crt
                                  # everything: Subject (CN/O), Issuer,
                                  # Validity, SANs; THE cert inspector
openssl x509 -noout -dates -in <cert>        # just notBefore/notAfter
openssl x509 -noout -subject -in <cert>      # just CN and groups (O=)
openssl req -noout -subject -in <file>.csr   # same for a CSR, BEFORE approving
sudo kubeadm certs check-expiration          # whole cluster's expiry table at once
sudo kubeadm certs renew <name|all>          # renew (restart components after)
```

Certs live in /etc/kubernetes/pki/ (etcd's under pki/etcd/); the
kubelet's in /var/lib/kubelet/pki/. "Which user/group is this cert
for" = -subject (CN = user, O = groups); "is it expired" = -dates;
"what hostnames does the apiserver cert cover" = -text, read the
SANs block.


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
k get po -o name                              # one per line: pod/<name>
```

Multi-field lines (killer.sh favorite) take a range loop; literal
separators are their own {"..."} chunks, and {end} is mandatory:

```sh
k get po -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.qosClass}{"\n"}{end}'
k get po -o jsonpath='{.items[?(@.status.qosClass=="Burstable")].metadata.name}'   # filter
```

Single quotes OUTSIDE the expression keep the inner double quotes
safe from the shell; filters and comparisons never work without
both layers. Drill: practice/output-formatting/03-jsonpath-range.

`-o name` is the fastest "just the names, to a file" answer
(`k get po -o name > <file>`) and feeds loops/xargs directly, BUT it
prints the `pod/` prefix, which `k delete`/`k describe` accept
happily. If the answer file must contain BARE names (no prefix), use
`k get po -o custom-columns=:metadata.name --no-headers` or jsonpath
instead; read the question's example output carefully before picking.

Modifiers that pair with both halves: `--no-headers` (when the answer
file must not contain the header row), `-A`, and `--sort-by=<path>`.
Copy column headers verbatim from the question when it dictates them.

## Heredocs: paste YAML straight where it belongs

```sh
kubectl apply -f - <<'EOF'          # no file at all; -f - = stdin
<yaml>
EOF

cat <<'EOF' > /path/file.yaml       # write a file (root shells)
<yaml>
EOF

sudo tee /path/file.yaml >/dev/null <<'EOF'   # root-owned path, non-root shell
<yaml>
EOF

ssh <node> "cat > /path/file.yaml" <<'EOF'    # write on ANOTHER node
<yaml>
EOF
```

Quoting decides expansion: `<<'EOF'` = literal (right for YAML with
$ in it); unquoted `<<EOF` = shell expands `$VAR`/`$(...)` inside
first (right for templating a value in). Literal `$TARGET` showing
up in the written file = you quoted when you should not have.
Marker word is arbitrary; pick one the content cannot contain.
Heredocs are for shapes kubectl cannot generate (static pods,
netpols, PVs); for standard objects `$do > file.yaml` stays faster.

## scp: files between nodes

```sh
scp /root/file node01:/root/            # push (source first, dest second)
scp node01:/opt/etcd-backup/snap.db /root/   # pull
scp -r /root/dir node01:/root/          # directories (push)
scp -r node01:/etc/kubernetes/pki /root/     # directories (pull)
scp -P 2222 file host:/path/            # port is CAPITAL -P (ssh uses -p)
```

With `-r` the SOURCE dir itself is created inside the destination:
`scp -r /root/dir node01:/root/` gives `/root/dir` on node01. To copy
only the CONTENTS into an existing dir, use `scp -r /root/dir/* ...`.

WHERE the answer file lives is graded: "save to /root/x.txt on
ckaXXXX" means the student host, not the node you are ssh-ed into.
Often no scp needed at all: `ssh <node> '<command>' > /root/x.txt`
runs remotely but writes LOCALLY.

## VS Code settings: the fast way

No digging through menus. `Ctrl+P` (Cmd+P on Mac), type `>` to get
the command palette, then just search the setting by name:

- `> auto save` - toggle Auto Save (saves on its own, no Ctrl+S)
- `> indent using spaces` - set tab width for the current file
- `> convert indentation to spaces` - fix a file that mixes tabs/spaces

Tabs are invalid in YAML, so keep Tab = 2 spaces for manifests.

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
