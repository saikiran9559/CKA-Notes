# Mock Exam C (killer.sh-style, zero overlap with Exams A and B)

The third full exam. Everything here is ground A and B never
touched: apiserver recovery, log forensics, ephemeral-container
debugging, taint-based node dedication, CronJob guardrails,
blue-green cutovers, the three probe types, deprecated API rescue,
default-deny ingress with namespace corridors, kube-proxy
internals, hand-built Pod DNS, cross-PV data migration, private
registry wiring, metrics-server installation, kubelet
reconfiguration, cluster-scoped RBAC repair, and join preparation.

Built for the KillerCoda **kubeadm 2-node** playground
(controlplane + node01, Cilium CNI). Run as root on the
controlplane.

## Rules

- Time budget: **120 minutes**, passing score **66%**.
- Allowed: kubernetes.io docs and subdomains. Not allowed: your
  notes, solution.sh, Google.
- Each question carries a **Quick Reference** line linking the
  official docs pages, mirroring the real exam UI; using them is
  part of the training.
- Never peek at `lab.sh verify` or `solution.sh` before your attempt.

## Sessions

KillerCoda free sessions last 1 hour; suggested split:

| Session | Questions | Budget |
|---|---|---|
| 1 | Q1-Q6 | ~60 min |
| 2 | Q7-Q12 | ~55 min |
| 3 | Q13-Q17 | ~50 min |

Q1 takes the apiserver down until you fix it; its cleanup restores
a pristine manifest if you get stuck. Q4 taints node01 and Q15
reconfigures its kubelet; run their cleanups before other work.

## Workflow per question

```bash
cd qNN-*/
bash lab.sh setup        # plants the scenario (and PROVES it)
cat question.md          # solve it, clock running
bash lab.sh verify       # exit 0 = full points
bash solution.sh         # only AFTER your attempt
bash lab.sh cleanup      # reset before the next question
```

Score the attempted set at any time: `bash grade.sh`

## Questions

| # | Topic | Weight | Time | Needs |
|---|---|---|---|---|
| 1 | kubectl dead: broken kube-apiserver manifest | 8% | 15 min | |
| 2 | CrashLoopBackOff forensics + env fix | 7% | 10 min | |
| 3 | Ephemeral debug container on a shell-less pod | 6% | 10 min | |
| 4 | Dedicate node01: taint + label + toleration | 6% | 10 min | 2-node |
| 5 | CronJob guardrails + manual trigger + suspend | 6% | 10 min | |
| 6 | Blue-green cutover via Service selector | 6% | 10 min | |
| 7 | startup/readiness/liveness probes gate a Service | 6% | 10 min | |
| 8 | Modernize a deprecated-API manifest | 5% | 8 min | |
| 9 | Default-deny ingress + namespaceSelector corridor | 7% | 12 min | |
| 10 | kube-proxy mode + iptables rule lifecycle | 5% | 8 min | kube-proxy |
| 11 | Pod with dnsPolicy None + custom dnsConfig | 5% | 8 min | |
| 12 | Data migration Job across two PVs | 6% | 12 min | |
| 13 | Private registry: dockerconfigjson + SA wiring | 5% | 8 min | |
| 14 | Install metrics-server (insecure-tls flag) + top | 6% | 12 min | internet |
| 15 | kubelet maxPods reconfiguration on node01 | 6% | 10 min | 2-node |
| 16 | ClusterRole for a Forbidden operator | 6% | 10 min | |
| 17 | Bootstrap token + CA hash for a future worker | 4% | 6 min | |

Domain mix: Troubleshooting ~31% (1, 2, 3, 8, 16 part),
Workloads & Scheduling ~26% (4, 5, 6, 7, 13 part),
Services & Networking ~22% (9, 10, 11, 6 part),
Cluster Architecture ~15% (14, 15, 16, 17), Storage 6% (12).
Across A+B+C every CKA competency area is now covered at least
once, most twice from different angles.

## After the exam

Redo every missed question on a fresh playground before rereading
solution.sh. The lesson is in the retry.
