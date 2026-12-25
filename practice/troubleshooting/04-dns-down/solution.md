# Scenario 04 walkthrough: every DNS lookup in the cluster fails

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

The first DNS question is always WHICH names fail. If only EXTERNAL
names fail while cluster names resolve, CoreDNS is alive but its
upstream/forwarding is broken (a Corefile problem). If internal AND
external BOTH fail, pods cannot reach the DNS server at all: the
server itself is gone or unreachable. That split is the diagnostic
fork for every DNS outage. This scenario is the second branch, and
the twist is HOW the server disappeared: nothing was deleted,
someone scaled the coredns deployment to zero, so the kube-dns
Service exists but has no endpoints. Restoring means scaling back,
not reinstalling.

## Step 1: confirm the symptom precisely

```bash
kubectl exec resolver -n dnsfix -- nslookup kubernetes.default
kubectl exec resolver -n dnsfix -- nslookup google.com
```

Expected: BOTH time out with "connection timed out; no servers
could be reached". Internal and external dead together rules out a
bad upstream (that would kill only external names) and points at
the DNS server being unreachable. So go look at who serves DNS.

## Step 2: check who serves DNS in kube-system

```bash
kubectl get deploy,svc -n kube-system | grep -i dns
```

Expected:

```
deployment.apps/coredns   0/0   0   0
service/kube-dns          ClusterIP 10.96.0.10 ...
```

The Service is still there, but the coredns deployment reads 0/0:
zero desired, zero running. Note the distinction: 0/2 would mean
two wanted and failing (go read pod logs); 0/0 means somebody
SCALED it down. Nothing is crashed, nothing is deleted, there is
simply no server behind the Service IP every pod's resolv.conf
points at.

## Step 3: scale CoreDNS back up

```bash
kubectl scale deployment coredns -n kube-system --replicas=2
```

2 is the kubeadm default replica count. This honors the constraint
to restore what is there: no new installs, no hand-crafted pods,
just the existing deployment returned to its intended size.

## Step 4: wait for the rollout

```bash
kubectl rollout status deploy/coredns -n kube-system --timeout=120s
```

Expected: "successfully rolled out". As the pods turn Ready, the
endpoints controller repopulates the kube-dns Service, and every
pod's existing resolv.conf (which never changed; it always pointed
at the Service ClusterIP) starts working again. No pod restarts
needed anywhere: the Service IP is stable, only the backends were
missing.

## Step 5: prove it

```bash
kubectl exec resolver -n dnsfix -- nslookup kubernetes.default.svc.cluster.local
bash lab.sh verify
```

Expected: the lookup answers with the kubernetes Service's
ClusterIP, and verify comes back green (CoreDNS ready, nslookup
working). Using the full FQDN avoids any search-domain ambiguity in
the proof.

## What to remember for the exam

- The DNS diagnostic fork: external-only failures = Corefile or
  upstream problem; internal AND external failures = the DNS server
  is unreachable or gone.
- Read replica counts carefully: 0/0 means scaled down (scale it
  up), 0/2 means crashing (read logs). Different numbers, different
  fixes.
- CoreDNS is a normal deployment (`coredns`) behind the Service
  named `kube-dns` in kube-system; kubeadm's default is 2 replicas.
- Because pods target the stable kube-dns ClusterIP, restoring the
  backends fixes all existing pods instantly; nothing needs
  recreating.
- "Restore what is there" constraints mean scale/rollback actions,
  not reinstalling or hand-building replacements.
