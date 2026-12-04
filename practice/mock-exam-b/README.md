# Mock Exam B (killer.sh-style, zero overlap with Exam A)

17 questions built from the post-Feb-2025 CKA curriculum, verified
against primary sources (kubernetes.io v1.34 docs, Linux Foundation
curriculum pages, gateway-api.sigs.k8s.io). Every topic here is NEW
ground: nothing repeats Mock Exam A.

Built for the KillerCoda **kubeadm 2-node** playground (controlplane +
node01, Cilium CNI). Run as root on the controlplane.

## Rules

- Time budget: **120 minutes**, passing score **66%**.
- Allowed: kubernetes.io, helm.sh, gateway-api.sigs.k8s.io docs.
  Not allowed: your notes, solution.sh, Google.
- Each question carries a **Quick Reference** line linking the
  official docs pages, mirroring the real exam UI; using them is
  part of the training.
- Never peek at `lab.sh verify` or `solution.sh` before your attempt.

## Sessions

KillerCoda free sessions last 1 hour; suggested split:

| Session | Questions | Budget |
|---|---|---|
| 1 | Q2-Q6 | ~55 min |
| 2 | Q7-Q12 | ~55 min |
| 3 | Q13-Q17, then Q1 LAST | ~60 min |

Q1 (cluster upgrade) changes every node permanently; do it LAST on
its playground (or on a dedicated one). Q3 leaves node01 cordoned
until its cleanup runs.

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
| 1 | kubeadm cluster upgrade, CP + worker | 8% | 20 min | 2-node, internet, LAST |
| 2 | CSR flow: client cert for a new user + RBAC | 7% | 14 min | |
| 3 | Overlapping PDBs block a drain | 7% | 12 min | 2-node |
| 4 | Native sidecar (initContainer restartPolicy Always) | 6% | 10 min | |
| 5 | HTTPRoute weighted canary + weight-0 rollback | 6% | 10 min | internet |
| 6 | StatefulSet without its headless Service | 6% | 10 min | |
| 7 | Helm install / upgrade --reuse-values / rollback | 7% | 12 min | internet |
| 8 | CRD install, explain, custom resource | 6% | 10 min | |
| 9 | PriorityClass on a live Deployment | 5% | 8 min | |
| 10 | Immutable ConfigMap, versioned swap | 5% | 8 min | |
| 11 | Stuck rollout: undo + strategy hardening | 6% | 10 min | |
| 12 | Generic ephemeral volume | 5% | 8 min | internet |
| 13 | CNI / CSI / CRI facts of this cluster | 5% | 8 min | |
| 14 | Ingress with TLS secret | 5% | 8 min | |
| 15 | Event forensics: pod kill vs crictl container kill | 6% | 10 min | 2-node |
| 16 | Service without endpoints + ExternalName | 5% | 10 min | |
| 17 | ResourceQuota admission trap + LimitRange | 5% | 10 min | |

Domain mix: Troubleshooting ~29% (3, 11, 15, 16, 17), Cluster
Architecture ~31% (1, 2, 7, 8, 13), Services & Networking ~22%
(5, 6 part, 14, 16 part), Workloads & Scheduling ~21% (4, 9, 10, 11
part), Storage ~5% (12). Architecture runs hot because the 2025
curriculum additions (Helm, CRDs, extension interfaces, upgrade)
all live there; Exam A leans the other way, together they balance.

## Research basis

Topic selection and technical facts come from a verified research
pass (Dec 2026): Linux Foundation CKA program-changes page, CNCF
CKA_Curriculum v1.37 PDF, kubernetes.io v1.34 upgrade/CSR/PDB/
sidecar/StatefulSet docs, gateway-api.sigs.k8s.io traffic-splitting
guide. Notables encoded in the questions:

- CSR keys follow current docs (3072-bit RSA, --embed-certs=true)
- Eviction rejects pods matched by MULTIPLE PDBs (Q3's trap)
- Native sidecars GA since v1.33, the only init restartPolicy value
- HTTPRoute weights are proportional; weight 0 = configured but muted
- StatefulSet serviceName is never validated; DNS silently missing
- kubeadm: upgrade apply on first CP only, upgrade node on workers

## After the exam

Redo every missed question on a fresh playground before rereading
solution.sh. The lesson is in the retry.
