# Scenario 01: Back up the Corefile, then turn on query logging

**Domain:** coredns | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The team wants DNS queries logged for an investigation, but ONLY
after a safe backup of the current configuration exists.

1. Save the current `coredns` ConfigMap (kube-system), as YAML, to
   `/root/coredns-backup.yaml`. The backup must capture the config
   BEFORE your change.
2. Edit the CoreDNS configuration so every query is logged (the
   `log` plugin, added inside the `.:53 { ... }` block).
3. Restart CoreDNS gracefully so the change takes effect (no
   deleting the Deployment).
4. Prove it: run a lookup from the pod `resolver` in namespace
   `dnslab`, then find that query logged by a coredns pod.

## Acceptance criteria

- [ ] /root/coredns-backup.yaml exists, is the ConfigMap, and does
      NOT contain the log plugin (pristine)
- [ ] live ConfigMap's Corefile contains `log`
- [ ] coredns pods restarted and Ready
- [ ] coredns pod logs show query lines (NOERROR entries)

## Hints

<details><summary>Hint 1: backup + where the config lives</summary>
`k get cm coredns -n kube-system -o yaml > /root/coredns-backup.yaml`
BEFORE editing. The Corefile is the only data key in that CM.
</details>

<details><summary>Hint 2: the edit and the restart</summary>
`k edit cm coredns -n kube-system`, add a line containing just
`log` next to `errors` inside the `.:53 {` block (indent like its
neighbors). Pods do not reload the CM instantly:
`k rollout restart deploy/coredns -n kube-system`, then
`k rollout status ...`.
</details>

<details><summary>Hint 3: proving it</summary>
`k exec resolver -n dnslab -- nslookup kubernetes.default`, then
`k logs -n kube-system -l k8s-app=kube-dns --tail=20`: with the log
plugin active every query prints a line ending in NOERROR/NXDOMAIN.
</details>
