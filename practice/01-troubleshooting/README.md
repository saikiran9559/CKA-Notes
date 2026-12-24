# Troubleshooting (30%)

Copies of every practice question in this CKA domain, gathered from the
topic folders, retake drills, and mock exams under `practice/`. The
originals stay where they were; the mock exam `grade.sh` scripts still
grade the originals, not these copies.

Each folder is self-contained: `bash lab.sh setup`, solve it, then
`bash lab.sh verify` and `bash lab.sh cleanup`.

| Question | Title | Source |
|---|---|---|
| [cni-cilium-02-cni-conf-missing](cni-cilium-02-cni-conf-missing/question.md) | Scenario 02: New pods stuck, node drifting NotReady | `../cni-cilium/02-cni-conf-missing` |
| [mock-exam-a-q11-manual-scheduling](mock-exam-a-q11-manual-scheduling/question.md) | Q11: Kill the scheduler, schedule manually, revive it | `../mock-exam-a/q11-manual-scheduling` |
| [mock-exam-a-q12-fix-kubelet](mock-exam-a-q12-fix-kubelet/question.md) | Q12: Node NotReady, fix the kubelet | `../mock-exam-a/q12-fix-kubelet` |
| [mock-exam-a-q13-etcd-backup-restore](mock-exam-a-q13-etcd-backup-restore/question.md) | Q13: etcd snapshot and restore | `../mock-exam-a/q13-etcd-backup-restore` |
| [mock-exam-b-q03-pdb-drain-blocked](mock-exam-b-q03-pdb-drain-blocked/question.md) | Q3: Node maintenance blocked, drain keeps failing | `../mock-exam-b/q03-pdb-drain-blocked` |
| [mock-exam-b-q15-events-crictl](mock-exam-b-q15-events-crictl/question.md) | Q15: Event forensics with kubectl and crictl | `../mock-exam-b/q15-events-crictl` |
| [mock-exam-b-q17-quota-limitrange](mock-exam-b-q17-quota-limitrange/question.md) | Q17: Pods silently not created: ResourceQuota and LimitRange | `../mock-exam-b/q17-quota-limitrange` |
| [mock-exam-c-q01-broken-apiserver](mock-exam-c-q01-broken-apiserver/question.md) | Q1: kubectl is dead: fix the kube-apiserver | `../mock-exam-c/q01-broken-apiserver` |
| [mock-exam-c-q02-crashloop-logs](mock-exam-c-q02-crashloop-logs/question.md) | Q2: CrashLoopBackOff forensics | `../mock-exam-c/q02-crashloop-logs` |
| [mock-exam-c-q03-kubectl-debug](mock-exam-c-q03-kubectl-debug/question.md) | Q3: No shell, no exec: debug with an ephemeral container | `../mock-exam-c/q03-kubectl-debug` |
| [mock-exam-c-q08-deprecated-apis](mock-exam-c-q08-deprecated-apis/question.md) | Q8: The manifest from 2018 | `../mock-exam-c/q08-deprecated-apis` |
| [mock-exam-d-q01-broken-controller-manager](mock-exam-d-q01-broken-controller-manager/question.md) | Q1: Deployments create no Pods | `../mock-exam-d/q01-broken-controller-manager` |
| [mock-exam-d-q02-containerd-down](mock-exam-d-q02-containerd-down/question.md) | Q2: node01 NotReady, kubelet is fine | `../mock-exam-d/q02-containerd-down` |
| [mock-exam-d-q03-init-container-stuck](mock-exam-d-q03-init-container-stuck/question.md) | Q3: Pod stuck in Init forever | `../mock-exam-d/q03-init-container-stuck` |
| [mock-exam-d-q04-insufficient-cpu](mock-exam-d-q04-insufficient-cpu/question.md) | Q4: Pending Pod: nobody has that much CPU | `../mock-exam-d/q04-insufficient-cpu` |
| [mock-exam-d-q17-broken-pod-hunt](mock-exam-d-q17-broken-pod-hunt/question.md) | Q17: Hunt the broken Pods across the cluster | `../mock-exam-d/q17-broken-pod-hunt` |
| [output-formatting-01-dictated-files](output-formatting-01-dictated-files/question.md) | Scenario 01: Four answer files, exact formats | `../output-formatting/01-dictated-files` |
| [output-formatting-02-find-the-fact](output-formatting-02-find-the-fact/question.md) | Scenario 02: Hunt three facts across the cluster | `../output-formatting/02-find-the-fact` |
| [output-formatting-03-jsonpath-range](output-formatting-03-jsonpath-range/question.md) | Scenario 03: jsonpath range loops (killer.sh style) | `../output-formatting/03-jsonpath-range` |
| [retake-drills-05-etcd-root-cause](retake-drills-05-etcd-root-cause/question.md) | Drill 5: kubectl is dead, but the apiserver is innocent | `../retake-drills/05-etcd-root-cause` |
| [retake-drills-06-oomkilled](retake-drills-06-oomkilled/question.md) | Drill 6: The app that keeps dying with exit code 137 | `../retake-drills/06-oomkilled` |
| [retake-drills-07-container-config-error](retake-drills-07-container-config-error/question.md) | Drill 7: Pod stuck in CreateContainerConfigError | `../retake-drills/07-container-config-error` |
| [retake-drills-2-01-namespace-stuck-terminating](retake-drills-2-01-namespace-stuck-terminating/question.md) | Drill 2-1: The namespace that refuses to die | `../retake-drills-2/01-namespace-stuck-terminating` |
| [retake-drills-2-02-node-wrong-dns](retake-drills-2-02-node-wrong-dns/question.md) | Drill 2-2: DNS dead on ONE node, CoreDNS is innocent | `../retake-drills-2/02-node-wrong-dns` |
| [retake-drills-3-02-failedmount-secret](retake-drills-3-02-failedmount-secret/question.md) | Drill 3-2: Stuck at ContainerCreating, logs are empty | `../retake-drills-3/02-failedmount-secret` |
| [retake-drills-3-03-evicted-ephemeral-storage](retake-drills-3-03-evicted-ephemeral-storage/question.md) | Drill 3-3: Pods keep vanishing and the node looks fine | `../retake-drills-3/03-evicted-ephemeral-storage` |
| [troubleshooting-01-app-service-chain](troubleshooting-01-app-service-chain/question.md) | Scenario 01: Users cannot reach the app (service chain) | `../troubleshooting/01-app-service-chain` |
| [troubleshooting-02-broken-scheduler](troubleshooting-02-broken-scheduler/question.md) | Scenario 02: Pods stuck Pending, no events (control plane) | `../troubleshooting/02-broken-scheduler` |
| [troubleshooting-03-kubelet-config-broken](troubleshooting-03-kubelet-config-broken/question.md) | Scenario 03: Node NotReady (kubelet crash-looping) | `../troubleshooting/03-kubelet-config-broken` |
| [troubleshooting-04-dns-down](troubleshooting-04-dns-down/question.md) | Scenario 04: Every DNS lookup in the cluster fails | `../troubleshooting/04-dns-down` |
| [troubleshooting-05-log-hunt](troubleshooting-05-log-hunt/question.md) | Scenario 05: Log hunt (container output streams) | `../troubleshooting/05-log-hunt` |
