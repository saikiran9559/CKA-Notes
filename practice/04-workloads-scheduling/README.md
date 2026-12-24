# Workloads and Scheduling (15%)

Copies of every practice question in this CKA domain, gathered from the
topic folders, retake drills, and mock exams under `practice/`. The
originals stay where they were; the mock exam `grade.sh` scripts still
grade the originals, not these copies.

Each folder is self-contained: `bash lab.sh setup`, solve it, then
`bash lab.sh verify` and `bash lab.sh cleanup`.

| Question | Title | Source |
|---|---|---|
| [mock-exam-a-q02-qos-eviction-order](mock-exam-a-q02-qos-eviction-order/question.md) | Q2: Find the Pods first to be terminated | `../mock-exam-a/q02-qos-eviction-order` |
| [mock-exam-a-q07-daemonset-all-nodes](mock-exam-a-q07-daemonset-all-nodes/question.md) | Q7: DaemonSet on ALL nodes, controlplane included | `../mock-exam-a/q07-daemonset-all-nodes` |
| [mock-exam-a-q08-one-pod-per-node](mock-exam-a-q08-one-pod-per-node/question.md) | Q8: Deployment with max one Pod per node | `../mock-exam-a/q08-one-pod-per-node` |
| [mock-exam-a-q16-multi-container-pod](mock-exam-a-q16-multi-container-pod/question.md) | Q16: Multi-container Pod with a shared volume | `../mock-exam-a/q16-multi-container-pod` |
| [mock-exam-a-q17-kustomize-hpa](mock-exam-a-q17-kustomize-hpa/question.md) | Q17: Kustomize, replace a ConfigMap scaler with an HPA | `../mock-exam-a/q17-kustomize-hpa` |
| [mock-exam-b-q04-native-sidecar](mock-exam-b-q04-native-sidecar/question.md) | Q4: Add a native sidecar to an existing Deployment | `../mock-exam-b/q04-native-sidecar` |
| [mock-exam-b-q06-statefulset-headless-dns](mock-exam-b-q06-statefulset-headless-dns/question.md) | Q6: StatefulSet Pods have no DNS identity | `../mock-exam-b/q06-statefulset-headless-dns` |
| [mock-exam-b-q09-priorityclass](mock-exam-b-q09-priorityclass/question.md) | Q9: PriorityClass for a critical workload | `../mock-exam-b/q09-priorityclass` |
| [mock-exam-b-q10-immutable-configmap](mock-exam-b-q10-immutable-configmap/question.md) | Q10: The ConfigMap that cannot be edited | `../mock-exam-b/q10-immutable-configmap` |
| [mock-exam-b-q11-rollout-undo-strategy](mock-exam-b-q11-rollout-undo-strategy/question.md) | Q11: Broken rollout: inspect, undo, harden | `../mock-exam-b/q11-rollout-undo-strategy` |
| [mock-exam-c-q04-taints-dedicated-node](mock-exam-c-q04-taints-dedicated-node/question.md) | Q4: Dedicate node01 to the analytics team | `../mock-exam-c/q04-taints-dedicated-node` |
| [mock-exam-c-q05-cronjob-controls](mock-exam-c-q05-cronjob-controls/question.md) | Q5: CronJob with operational guardrails | `../mock-exam-c/q05-cronjob-controls` |
| [mock-exam-c-q06-blue-green-switch](mock-exam-c-q06-blue-green-switch/question.md) | Q6: Blue-green cutover by Service selector | `../mock-exam-c/q06-blue-green-switch` |
| [mock-exam-c-q07-probes-gating](mock-exam-c-q07-probes-gating/question.md) | Q7: Three probes gate a Service | `../mock-exam-c/q07-probes-gating` |
| [mock-exam-c-q13-image-pull-secret](mock-exam-c-q13-image-pull-secret/question.md) | Q13: Wire up a private registry | `../mock-exam-c/q13-image-pull-secret` |
| [mock-exam-d-q07-indexed-job](mock-exam-d-q07-indexed-job/question.md) | Q7: Parallel Indexed Job | `../mock-exam-d/q07-indexed-job` |
| [mock-exam-d-q09-security-context](mock-exam-d-q09-security-context/question.md) | Q9: Pod hardened by securityContext | `../mock-exam-d/q09-security-context` |
| [mock-exam-d-q10-hpa-behavior](mock-exam-d-q10-hpa-behavior/question.md) | Q10: HPA with scaling behavior rules | `../mock-exam-d/q10-hpa-behavior` |
| [mock-exam-d-q11-secrets-consume](mock-exam-d-q11-secrets-consume/question.md) | Q11: Secrets three ways: decode, mount, inject | `../mock-exam-d/q11-secrets-consume` |
| [mock-exam-d-q14-daemonset-update-strategy](mock-exam-d-q14-daemonset-update-strategy/question.md) | Q14: The DaemonSet that refuses to update | `../mock-exam-d/q14-daemonset-update-strategy` |
| [mock-exam-d-q15-label-surgery](mock-exam-d-q15-label-surgery/question.md) | Q15: Label and selector surgery at speed | `../mock-exam-d/q15-label-surgery` |
| [mock-exam-d-q16-replica-canary](mock-exam-d-q16-replica-canary/question.md) | Q16: Canary by replica ratio behind one Service | `../mock-exam-d/q16-replica-canary` |
| [static-pods-01-wrong-directory](static-pods-01-wrong-directory/question.md) | Scenario 01: The static pod that never appeared (silently) | `../static-pods/01-wrong-directory` |
| [static-pods-02-rejected-yaml](static-pods-02-rejected-yaml/question.md) | Scenario 02: Manifest in the right place, pod still missing | `../static-pods/02-rejected-yaml` |
| [static-pods-03-crashloop-command](static-pods-03-crashloop-command/question.md) | Scenario 03: Static pod visible but crash-looping | `../static-pods/03-crashloop-command` |
| [static-pods-04-image-pull](static-pods-04-image-pull/question.md) | Scenario 04: Static pod stuck pulling its image | `../static-pods/04-image-pull` |
