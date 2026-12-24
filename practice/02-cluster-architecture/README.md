# Cluster Architecture, Installation and Configuration (25%)

Copies of every practice question in this CKA domain, gathered from the
topic folders, retake drills, and mock exams under `practice/`. The
originals stay where they were; the mock exam `grade.sh` scripts still
grade the originals, not these copies.

Each folder is self-contained: `bash lab.sh setup`, solve it, then
`bash lab.sh verify` and `bash lab.sh cleanup`.

| Question | Title | Source |
|---|---|---|
| [cni-cilium-01-identify-the-cni](cni-cilium-01-identify-the-cni/question.md) | Scenario 01: Identify and document this cluster's CNI | `../cni-cilium/01-identify-the-cni` |
| [helm-01-repo-search-install](helm-01-repo-search-install/question.md) | Scenario 01: Add a repo and install a specific chart version | `../helm/01-repo-search-install` |
| [helm-02-upgrade-rollback](helm-02-upgrade-rollback/question.md) | Scenario 02: Upgrade a release, then roll it back | `../helm/02-upgrade-rollback` |
| [helm-03-find-and-uninstall](helm-03-find-and-uninstall/question.md) | Scenario 03: Find the stray release and remove it | `../helm/03-find-and-uninstall` |
| [helm-04-values-file-precedence](helm-04-values-file-precedence/question.md) | Scenario 04: Install with a values file, then prove which value won | `../helm/04-values-file-precedence` |
| [helm-05-deployed-but-broken](helm-05-deployed-but-broken/question.md) | Scenario 05: helm says deployed, the app says otherwise | `../helm/05-deployed-but-broken` |
| [mock-exam-a-q01-kubeconfig-extract](mock-exam-a-q01-kubeconfig-extract/question.md) | Q1: Extract information from a kubeconfig | `../mock-exam-a/q01-kubeconfig-extract` |
| [mock-exam-a-q06-rbac-api-from-pod](mock-exam-a-q06-rbac-api-from-pod/question.md) | Q6: RBAC for a ServiceAccount, then query the API from inside a Pod | `../mock-exam-a/q06-rbac-api-from-pod` |
| [mock-exam-a-q10-static-pod-service](mock-exam-a-q10-static-pod-service/question.md) | Q10: Static Pod plus NodePort Service | `../mock-exam-a/q10-static-pod-service` |
| [mock-exam-a-q14-cert-expiration](mock-exam-a-q14-cert-expiration/question.md) | Q14: How long are the cluster certificates valid? | `../mock-exam-a/q14-cert-expiration` |
| [mock-exam-b-q01-cluster-upgrade](mock-exam-b-q01-cluster-upgrade/question.md) | Q1: Upgrade the cluster with kubeadm | `../mock-exam-b/q01-cluster-upgrade` |
| [mock-exam-b-q02-csr-new-user](mock-exam-b-q02-csr-new-user/question.md) | Q2: Onboard a new user with a client certificate (CSR flow) | `../mock-exam-b/q02-csr-new-user` |
| [mock-exam-b-q07-helm-lifecycle](mock-exam-b-q07-helm-lifecycle/question.md) | Q7: Helm release lifecycle: install, upgrade, rollback | `../mock-exam-b/q07-helm-lifecycle` |
| [mock-exam-b-q08-crd-custom-resources](mock-exam-b-q08-crd-custom-resources/question.md) | Q8: CRDs and custom resources | `../mock-exam-b/q08-crd-custom-resources` |
| [mock-exam-b-q13-cni-csi-cri-facts](mock-exam-b-q13-cni-csi-cri-facts/question.md) | Q13: Extension interfaces: CNI, CSI, CRI facts | `../mock-exam-b/q13-cni-csi-cri-facts` |
| [mock-exam-c-q14-metrics-server](mock-exam-c-q14-metrics-server/question.md) | Q14: Install metrics-server and read the numbers | `../mock-exam-c/q14-metrics-server` |
| [mock-exam-c-q15-kubelet-maxpods](mock-exam-c-q15-kubelet-maxpods/question.md) | Q15: Reconfigure the kubelet: maxPods on node01 | `../mock-exam-c/q15-kubelet-maxpods` |
| [mock-exam-c-q16-clusterrole-forbidden](mock-exam-c-q16-clusterrole-forbidden/question.md) | Q16: The operator that may not list nodes | `../mock-exam-c/q16-clusterrole-forbidden` |
| [mock-exam-c-q17-join-token](mock-exam-c-q17-join-token/question.md) | Q17: Prepare a join command for a new worker | `../mock-exam-c/q17-join-token` |
| [mock-exam-d-q08-sa-token-kubeconfig](mock-exam-d-q08-sa-token-kubeconfig/question.md) | Q8: A kubeconfig for the CI bot (ServiceAccount token) | `../mock-exam-d/q08-sa-token-kubeconfig` |
| [mock-exam-d-q13-controlplane-facts](mock-exam-d-q13-controlplane-facts/question.md) | Q13: Document the control plane configuration | `../mock-exam-d/q13-controlplane-facts` |
| [retake-drills-01-deb-cri-setup](retake-drills-01-deb-cri-setup/question.md) | Drill 1: Install the Kubernetes packages from .deb files and configure the CRI | `../retake-drills/01-deb-cri-setup` |
| [retake-drills-02-kubeadm-init](retake-drills-02-kubeadm-init/question.md) | Drill 2: Bootstrap the cluster with kubeadm init | `../retake-drills/02-kubeadm-init` |
| [retake-drills-03-rejoin-worker](retake-drills-03-rejoin-worker/question.md) | Drill 3: Bring a reset worker back into the cluster | `../retake-drills/03-rejoin-worker` |
| [retake-drills-04-cert-manager-resources](retake-drills-04-cert-manager-resources/question.md) | Drill 4: Work with cert-manager's custom resources | `../retake-drills/04-cert-manager-resources` |
| [retake-drills-08-helm-template-values](retake-drills-08-helm-template-values/question.md) | Drill 8: Render a Helm chart with custom values (the Argo CD shape) | `../retake-drills/08-helm-template-values` |
| [retake-drills-09-group-rbac-impersonation](retake-drills-09-group-rbac-impersonation/question.md) | Drill 9: Grant access to a GROUP and prove it with impersonation | `../retake-drills/09-group-rbac-impersonation` |
| [retake-drills-10-static-pod-worker](retake-drills-10-static-pod-worker/question.md) | Drill 10: Static Pod on the WORKER node | `../retake-drills/10-static-pod-worker` |
| [retake-drills-2-03-apiserver-admission-flag](retake-drills-2-03-apiserver-admission-flag/question.md) | Drill 2-3: Flip an apiserver flag and live to tell about it | `../retake-drills-2/03-apiserver-admission-flag` |
| [retake-drills-2-04-aggregated-clusterrole](retake-drills-2-04-aggregated-clusterrole/question.md) | Drill 2-4: A ClusterRole that assembles itself | `../retake-drills-2/04-aggregated-clusterrole` |
| [retake-drills-3-01-broken-kubeconfig](retake-drills-3-01-broken-kubeconfig/question.md) | Drill 3-1: The kubeconfig that lies twice | `../retake-drills-3/01-broken-kubeconfig` |
| [retake-drills-3-04-rbac-resourcenames](retake-drills-3-04-rbac-resourcenames/question.md) | Drill 3-4: Read ONE secret, not the keys to the kingdom | `../retake-drills-3/04-rbac-resourcenames` |
