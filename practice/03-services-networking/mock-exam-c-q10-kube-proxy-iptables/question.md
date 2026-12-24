# Q10: What kube-proxy actually programs

**Domain:** Services & Networking | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [kube-proxy](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-proxy/) | [Virtual IPs and Service Proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(If the cluster runs without kube-proxy, setup tells you to skip.)

## Task

Confirm kube-proxy works and see the rules it writes:

1. Determine the configured kube-proxy MODE from its configuration
   in the cluster and write it into `/opt/course/10/mode.txt`
   (if the config value is empty, write the default that gets used:
   `iptables`)
2. Create Deployment `probe-web` (1 replica, image `nginx:1-alpine`)
   in Namespace `project-proxy` and expose it as ClusterIP Service
   `probe-web` on port 80
3. On the controlplane, write ALL iptables rules that mention the
   Service's ClusterIP into `/opt/course/10/rules.txt`
4. Delete the Service again and confirm its rules are gone; append
   the (empty) second scan as proof to the same file after a line
   `--- after delete ---`

## Acceptance criteria

- [ ] `mode.txt` matches the kube-proxy ConfigMap value (or the default)
- [ ] `rules.txt` holds KUBE-SERVICES rules for the ClusterIP and the empty after-delete scan
- [ ] Service deleted at the end, Deployment still running

## Hints

<details><summary>Hint 1: where the mode lives</summary>
`k -n kube-system get cm kube-proxy -o yaml | grep mode` (the field
is in config.conf). Empty string means the platform default:
iptables on Linux.
</details>

<details><summary>Hint 2: catching the rules</summary>
Get the ClusterIP first (`k -n project-proxy get svc`), then
`iptables-save | grep <CLUSTER-IP>`. You will see the KUBE-SERVICES
jump chain referencing the Service name. After `k delete svc`,
rerun the same grep: kube-proxy removes the rules within seconds.
</details>
