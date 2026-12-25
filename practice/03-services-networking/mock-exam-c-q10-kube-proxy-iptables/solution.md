# Q10 walkthrough: what kube-proxy actually programs

`solution.sh` runs the fix end to end; this file explains each step
and WHY a ClusterIP is nothing but rules.

## The mental model first

A ClusterIP is NOT a network interface, not a process, and nothing
ever "listens" on it. It exists only as packet-rewriting rules
(iptables, ipvs, or nftables, depending on mode) that kube-proxy
programs on EVERY node, translating "traffic to ClusterIP:port" into
"DNAT to one of the endpoint pod IPs". That is why you cannot ping a
ClusterIP, and why a broken kube-proxy breaks Services while pods and
DNS look fine. This task makes the model visible: read the configured
mode, create a Service, watch its rules appear in `iptables-save`,
delete it, watch kube-proxy garbage-collect them.

## Step 1: read the configured kube-proxy mode

```bash
MODE=$(kubectl -n kube-system get cm kube-proxy -o jsonpath='{.data.config\.conf}' \
  | grep '^mode:' | awk '{print $2}' | tr -d '"')
[ -z "$MODE" ] && MODE=iptables
echo "$MODE" > /opt/course/10/mode.txt
cat /opt/course/10/mode.txt
```

Expected: usually `iptables`. kube-proxy's config lives in the
`kube-proxy` ConfigMap in kube-system, under the `config.conf` key
(note the escaped dot in the jsonpath). The `mode:` field is often an
EMPTY string, which means "platform default", and the default on
Linux is iptables; the task says to write the default in that case,
hence the `[ -z ]` fallback.

## Step 2: create the workload and the Service

```bash
kubectl -n project-proxy create deployment probe-web --image=nginx:1-alpine --replicas=1
kubectl rollout status -n project-proxy deploy/probe-web --timeout=120s
kubectl -n project-proxy expose deployment probe-web --port=80
sleep 5    # give kube-proxy a sync round
```

Expected: deployment rolls out, `service/probe-web exposed`. The
short sleep matters: kube-proxy syncs rules periodically, so the
iptables entries appear a few seconds after the Service object does.
The pod must be READY before exposing, otherwise some rules differ
(no endpoints means a REJECT-style rule instead of a DNAT chain).

## Step 3: capture the rules for the ClusterIP

```bash
CIP=$(kubectl -n project-proxy get svc probe-web -o jsonpath='{.spec.clusterIP}')
echo "ClusterIP: $CIP"
iptables-save | grep "$CIP" > /opt/course/10/rules.txt
cat /opt/course/10/rules.txt
```

Expected: a KUBE-SERVICES rule like

```
-A KUBE-SERVICES -d 10.x.y.z/32 -p tcp -m comment --comment "project-proxy/probe-web cluster IP" --dport 80 -j KUBE-SVC-...
```

The comment literally names the namespace and Service: kube-proxy
annotates its rules, which is what makes `iptables-save | grep`
usable for debugging. The jump target KUBE-SVC-... chain then load
balances to KUBE-SEP-... (one per endpoint) doing the actual DNAT to
the pod IP. `iptables-save` is the right reader: it dumps all tables
in one grep-able stream, unlike `iptables -L`.

## Step 4: delete the Service and prove the rules vanish

```bash
kubectl -n project-proxy delete svc probe-web
sleep 8
echo '--- after delete ---' >> /opt/course/10/rules.txt
iptables-save | grep "$CIP" >> /opt/course/10/rules.txt || true
cat /opt/course/10/rules.txt
```

Expected: nothing after the `--- after delete ---` marker. Within a
sync round kube-proxy removes every rule for the deleted Service;
the `|| true` keeps the script alive because grep exits non-zero on
zero matches, which here is the SUCCESS case. The Deployment keeps
running untouched: pods do not depend on the Service existing.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: mode.txt matches the ConfigMap (or default),
rules.txt holds the KUBE-SERVICES lines plus the empty after-delete
scan, Service gone, Deployment still running.

## What to remember for the exam

- ClusterIPs are virtual: only kube-proxy rules on each node, no
  interface, no listener, not pingable. Service broken + pods fine =
  look at kube-proxy.
- kube-proxy config lives in the kube-system ConfigMap `kube-proxy`,
  key `config.conf`; empty `mode:` means the default, iptables on
  Linux.
- `iptables-save | grep <ClusterIP or svc name>` is the fast way to
  see what kube-proxy programmed; rule comments carry
  `namespace/service`.
- Rules appear and disappear asynchronously (sync rounds); wait a
  few seconds before declaring them missing.
- `grep` with no matches exits 1; in scripts under `set -e`, append
  `|| true` when an empty result is the expected outcome.
