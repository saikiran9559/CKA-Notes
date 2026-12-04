# Mock Exam A (killer.sh-style)

17 questions at simulator difficulty: multi-step tasks, combined
domains, answer files under `/opt/course/<n>/`, exact names graded.
Built for the KillerCoda **kubeadm 2-node** playground (controlplane +
node01, Cilium CNI). Run everything as root on the controlplane.

## Rules

- Time budget: **120 minutes** for all 17 questions.
- Passing score: **66%** (weights below, like the real exam).
- Allowed: kubernetes.io docs, helm docs, etcd docs. Not allowed:
  your notes, the solution.sh files, Google.
- Each question carries a **Quick Reference** line linking the
  official docs pages, mirroring the real exam UI; using them is
  part of the training.
- Never peek at `lab.sh verify` or `solution.sh` before your attempt.

## Sessions

KillerCoda free sessions last 1 hour, so split the exam:

| Session | Questions | Budget |
|---|---|---|
| 1 | Q1-Q6 | ~55 min |
| 2 | Q7-Q12 | ~60 min |
| 3 | Q13-Q17 | ~55 min |

Q13 (etcd restore) rolls cluster state back; always do it LAST in
its session. Q12 breaks node01's kubelet; run its cleanup before
moving on.

## Workflow per question

```bash
cd qNN-*/
bash lab.sh setup        # plants the scenario
cat question.md          # solve it, clock running
bash lab.sh verify       # exit 0 = full points
bash solution.sh         # only AFTER your attempt
bash lab.sh cleanup      # reset before the next question
```

Score the whole session at any point:

```bash
bash grade.sh            # runs verify for every question you set up
```

## Questions

| # | Topic | Weight | Time | Needs |
|---|---|---|---|---|
| 1 | Kubeconfig contexts + cert decode | 4% | 6 min | |
| 2 | QoS classes, first pods to be evicted | 4% | 6 min | |
| 3 | Ingress to Gateway API migration | 6% | 10 min | internet |
| 4 | PV, PVC, Deployment mount | 5% | 8 min | |
| 5 | StorageClass + Job with dynamic PVC | 6% | 12 min | internet |
| 6 | RBAC SA + curl the API from a Pod | 7% | 12 min | |
| 7 | DaemonSet on all nodes incl controlplane | 5% | 8 min | |
| 8 | Deployment, max one Pod per node | 6% | 10 min | 2-node |
| 9 | NetworkPolicy egress lockdown | 7% | 12 min | |
| 10 | Static Pod + NodePort Service | 5% | 8 min | |
| 11 | Kill scheduler, schedule manually | 6% | 12 min | 2-node |
| 12 | Fix broken kubelet on node01 | 8% | 12 min | 2-node |
| 13 | etcd snapshot + restore | 8% | 15 min | do LAST |
| 14 | Certificate expiry with openssl/kubeadm | 4% | 6 min | |
| 15 | CoreDNS custom domain rewrite | 6% | 12 min | |
| 16 | Multi-container Pod, shared volume | 5% | 10 min | |
| 17 | Kustomize overlays + HPA | 8% | 15 min | |

Domain mix: Troubleshooting 30% (11, 12, 13, parts of 9/15),
Architecture 25% (1, 6, 10, 14), Networking 19% (3, 9, 15),
Workloads & Scheduling 15% (2, 7, 8, 16, 17), Storage 11% (4, 5).

## After the exam

For every question you missed: redo it from scratch on a fresh
playground before reading solution.sh a second time. The simulator
lesson is in the retry, not the read.
