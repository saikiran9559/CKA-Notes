# Mock Exam D (killer.sh-style, zero overlap with Exams A, B and C)

Fourth and final exam of the series. Fresh ground only:
controller-manager failure, container runtime outage,
init-container deadlocks, impossible resource requests, Gateway
TLS termination with HTTP redirect, externalTrafficPolicy Local,
Indexed Jobs, ServiceAccount-token kubeconfigs with the built-in
view role, securityContext enforcement, HPA scaling behavior,
secret consumption, PV Retain/Released rescue, control plane
config forensics, DaemonSet update strategies, imperative label
surgery, replica-ratio canaries, and a cluster-wide triage sweep.

Built for the KillerCoda **kubeadm 2-node** playground
(controlplane + node01, Cilium CNI). Run as root on the
controlplane.

## Rules

- Time budget: **120 minutes**, passing score **66%**.
- Allowed: kubernetes.io docs and subdomains
  (gateway-api.sigs.k8s.io included). Not allowed: your notes,
  solution.sh, Google.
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
| 3 | Q13-Q17 | ~45 min |

Q1 breaks the controller-manager and Q2 stops containerd on
node01; both cleanups restore everything. Q10 and Q12 install
infra (metrics-server, local-path) during setup; they need
internet.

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
| 1 | Deployments create no Pods: broken controller-manager | 8% | 15 min | |
| 2 | node01 NotReady: containerd stopped | 7% | 12 min | 2-node |
| 3 | Pod stuck in Init: missing dependency Service | 6% | 10 min | |
| 4 | Pending: Insufficient cpu, right-size requests | 6% | 8 min | |
| 5 | Gateway TLS termination + HTTP-to-HTTPS redirect | 7% | 14 min | internet |
| 6 | NodePort 30080 + externalTrafficPolicy Local | 6% | 10 min | 2-node, kube-proxy |
| 7 | Indexed Job, 6 completions, parallelism 2 | 6% | 10 min | |
| 8 | SA token kubeconfig + built-in view ClusterRole | 6% | 12 min | |
| 9 | securityContext: users, groups, read-only root | 5% | 8 min | |
| 10 | HPA with anti-flapping behavior rules | 6% | 10 min | internet |
| 11 | Secrets: decode, mount read-only, env inject | 5% | 8 min | |
| 12 | Patch PV to Retain before PVC decommission | 6% | 10 min | internet |
| 13 | Control plane configuration facts | 5% | 8 min | |
| 14 | DaemonSet OnDelete freeze -> RollingUpdate | 5% | 10 min | |
| 15 | Imperative label/annotation/selector surgery | 5% | 8 min | |
| 16 | 25% canary via replica ratio, one Service | 5% | 10 min | |
| 17 | Cluster-wide broken-pod triage sweep | 6% | 10 min | |

Domain mix: Troubleshooting ~33% (1, 2, 3, 4, 17), Workloads &
Scheduling ~32% (7, 9, 10, 11, 14, 15, 16 part), Services &
Networking ~18% (5, 6, 16 part), Cluster Architecture ~11%
(8, 13), Storage 6% (12). Exams A-D together cover every CKA
competency at least twice from different angles; D leans into the
Troubleshooting and Workloads depth the real exam weights highest.

## After the exam

Redo every missed question on a fresh playground before rereading
solution.sh. The lesson is in the retry.
