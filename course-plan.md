# KodeKloud course: watch or skip

Triage of the course modules (repo docs/ folder) for someone who runs
Kubernetes daily but rarely touches the cluster-admin side. Three
levels: WATCH (real gap), SKIM (know it, verify exam-level details at
1.5x or read the notes md instead), SKIP (daily routine or obsolete).

Practice tests are not videos: do every practice test even in SKIP
sections, they are the actual prep.

## 01 Introduction: SKIP

Course logistics only.

## 02 Core Concepts: mostly SKIP

- SKIM: Cluster Architecture: quick component overview, good warm-up
- SKIP: Docker vs ContainerD, ETCD for Beginners (see note below on
  crictl), Pods, ReplicaSets, Deployments, Namespaces, Services
  basics: this is daily work
- WATCH: ETCD in Kubernetes (feeds the etcd backup/restore exam task)
- SKIM: Kube-API-Server, Controller-Manager, Scheduler, Kubelet,
  Kube-Proxy: only for where configs/manifests live
  (/etc/kubernetes/manifests), which matters for troubleshooting
- WATCH: Imperative Commands with kubectl: speed technique, pays for
  itself in the exam
- Catch-up from the skipped Docker videos: 10 minutes of crictl on any
  node (crictl ps -a, crictl logs)

## 03 Scheduling: half and half

- SKIP: Labels and Selectors, Node Selectors: daily work
- SKIM: Taints and Tolerations, Node Affinity, the vs video, Resource
  Limits, DaemonSets: familiar, but exam wants exact syntax from
  memory
- WATCH: Manual Scheduling (nodeName), Static Pods, Multiple
  Schedulers, Configuring Schedulers: rarely used at work, exam
  favorites

## 04 Logging and Monitoring: SKIM

Short section. kubectl top needs metrics-server; kubectl logs -f
basics. One pass at 1.5x.

## 05 Application Lifecycle Management: mostly SKIP

- SKIP: Rolling updates and rollback, env variables, ConfigMaps,
  Secrets, self-healing: daily work
- WATCH: Commands and Arguments (Docker + Kubernetes): the
  ENTRYPOINT/CMD vs command/args mapping is a classic exam trip
- SKIM: Multi-container pods, design patterns, Init containers
- Note: the course has no real HPA/autoscaling video; cover workload
  autoscaling from kubernetes.io (it is on the 2025 curriculum)

## 06 Cluster Maintenance: WATCH ALL

The core gap. OS upgrades (drain/cordon/uncordon), Kubernetes version
policy, cluster upgrade with kubeadm, backup and restore, working with
etcdctl. Do both backup-and-restore practice tests twice.

## 07 Security: WATCH most

- WATCH: TLS in Kubernetes series (TLS basics can be skimmed),
  View Certificate Details, Certificate API, API Groups,
  Authorization, RBAC, Cluster Roles, Service Accounts, Network
  Policies
- SKIM: Security Primitives, Authentication, kubeconfig, Image
  Security, Security Context, kubectx/kubens
- Cert expiry and openssl x509 inspection show up in troubleshooting
  questions; do not skip the certificate videos

## 08 Storage: WATCH the Kubernetes half

- SKIP: Introduction to Docker Storage, Storage in Docker, Volume
  Driver Plugins in Docker
- WATCH: CSI, Volumes, PV, PVC, Using PVC in Pods, Storage Class
- Small domain (10%) but easy points; syntax from memory

## 09 Networking: selective

- SKIP: prerequisite videos on switching/routing, DNS, network
  namespaces, Docker networking: familiar ground (CoreDNS prereq is
  worth a skim)
- WATCH: Prerequisite CNI, Cluster Networking, Pod Networking, CNI in
  Kubernetes, Service Networking, DNS in Kubernetes, CoreDNS in
  Kubernetes, Ingress (both videos)
- SKIP: all four weave videos (CNI-weave, ipam-weave and their
  practice tests): Weave is retired and off the exam
- MISSING from the course: Gateway API (GatewayClass, Gateway,
  HTTPRoute). It is on the exam; learn it from kubernetes.io and
  killercoda instead

## 10 Design and Install a Cluster: SKIM

Conceptual. Watch ETCD in HA (stacked vs external topology); skim the
rest.

## 11 Install Kubernetes the kubeadm way: WATCH + DO

Watch the demo, then actually build the cluster; the course repo's
kubeadm-clusters/ guides (virtualbox, apple-silicon, aws variants)
are maintained and walk through it end to end.

## 12 Troubleshooting: WATCH ALL + DO ALL

Biggest exam domain (30%). Application failure, control plane failure,
worker node failure, network troubleshooting. Do every practice test;
log the interesting ones in 01-troubleshooting/scenarios.md.

## 13 Other Topics: WATCH

JSONPath and Advanced kubectl Commands: short, and -o
jsonpath/custom-columns questions are free points if practiced.

## 14-16 Lightning Labs, Mock Exams, Ultimate Mocks: DO ALL

Labs, not videos. Schedule them in week 3-4 before killer.sh.

## 17 Tips and Tricks: READ

Text notes; read once before booking.

## Not in the course at all (2025 curriculum additions)

Cover these from kubernetes.io docs and killercoda scenarios:

- Gateway API
- Helm and Kustomize to manage cluster components (remember: Kustomize
  docs are NOT available during the exam)
- CRDs and operators
- Workload autoscaling (HPA)
