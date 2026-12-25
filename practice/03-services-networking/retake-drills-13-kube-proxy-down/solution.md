# Drill 13 walkthrough: Pods fine, Services dead

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A Service ClusterIP is not a real address. No interface owns it;
kube-proxy programs iptables (or ipvs) rules on EVERY node that
translate "packet to the VIP" into "packet to one of the Pod IPs".
Three consequences drive this drill:

1. "Pod IP works, ClusterIP times out" is a fingerprint, not a
   mystery: the app is fine and the CNI is fine (pod routing works),
   only the VIP translation layer is dead. That layer IS kube-proxy.
2. kube-proxy runs as a DaemonSet in kube-system. If its pods stop
   running, the rules go stale or empty and every Service dies while
   every Pod stays reachable.
3. A DaemonSet keeps rollout history like a Deployment. When someone
   pushed a broken image, `rollout undo` restores the previous
   working revision WITHOUT anyone having to remember the exact tag.

## Step 1: reproduce both symptoms

```bash
CIP=$(kubectl -n project-net get svc probe -o jsonpath='{.spec.clusterIP}')
PIP=$(kubectl -n project-net get pods -o wide --no-headers | awk '{print $6; exit}')
curl -s -m 3 "http://$CIP"    # hangs, then times out
curl -s -m 3 "http://$PIP"    # nginx welcome page
```

Expected: the ClusterIP times out, the Pod IP answers instantly.
This split clears the app and the CNI in one move and points
straight at the VIP layer: kube-proxy.

## Step 2: look at kube-proxy and confirm the rules are gone

```bash
kubectl -n kube-system get ds,pods | grep kube-proxy
iptables-save | grep KUBE-SERVICES
```

Expected: the DaemonSet image is
`registry.k8s.io/kube-proxy:v0.0.0-broken` and the pods sit in
ImagePullBackOff; the KUBE-SERVICES chain carries no Service rules.
No running kube-proxy means nobody programs the VIPs. Root cause
found: the colleague "updated" the DaemonSet to a tag that does not
exist.

## Step 3: record the broken component

```bash
echo "kube-proxy" > /opt/course/r13/component.txt
```

The task grades the file content; write it as soon as the diagnosis
is certain so a later timeout cannot cost the point.

## Step 4: roll the DaemonSet back, do not retype the tag

```bash
kubectl -n kube-system rollout history ds/kube-proxy
kubectl -n kube-system rollout undo ds/kube-proxy
kubectl -n kube-system rollout status ds/kube-proxy --timeout=180s
```

Expected: history shows two revisions; `undo` returns to revision 1,
which carries the correct image, and `rollout status` ends with
"successfully rolled out". The task forbids writing the image tag by
hand, and the rollback is also the safer exam move: it cannot
introduce a typo under pressure.

## Step 5: wait for the resync, then prove the VIP

kube-proxy rewrites the KUBE-SERVICES chains on its sync loop after
startup; give it up to ~30s.

```bash
CIP=$(kubectl -n project-net get svc probe -o jsonpath='{.spec.clusterIP}')
for i in $(seq 1 20); do
  curl -s -m 3 "http://$CIP" >/dev/null 2>&1 && break
  sleep 5
done
curl -s -m 5 "http://$CIP" | head -4
iptables-save | grep -c 'probe'
```

Expected: the curl returns the nginx page and `iptables-save` counts
several rules mentioning `probe` again. Both symptoms from step 1
are gone, so the fix is complete.

## Step 6: run the grader

```bash
bash lab.sh verify
```

Expected: 4/4 green (component.txt, restored image, pods Running on
all nodes, VIP answering). If the VIP check fails, kube-proxy may
still be resyncing; retry in 30s.

## What to remember for the exam

- "Pod IP works, ClusterIP dead" always means the VIP layer, and
  the VIP layer is kube-proxy. Do not debug the app or the CNI.
- kube-proxy is a DaemonSet in kube-system; check it with
  `kubectl -n kube-system get ds,pods | grep kube-proxy`.
- DaemonSets support `rollout history`, `rollout undo` and
  `rollout status` exactly like Deployments; undo beats retyping an
  image tag you would have to look up.
- `iptables-save | grep KUBE-SERVICES` (or grep for the Service
  name) shows whether Service rules are actually programmed.
- After fixing kube-proxy, VIPs come back only after the sync loop
  runs; wait ~30s before declaring the fix failed.
