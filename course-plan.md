# KodeKloud course: watch or skip

Triage of the course modules (repo docs/ folder) for someone who runs
Kubernetes daily but rarely touches the cluster-admin side. Three
levels: WATCH (real gap), SKIM (know it, verify exam-level details at
1.5x or read the notes md instead), SKIP (daily routine or obsolete).

The number in parentheses is the lesson's file number inside that
module's folder in the course repo
(github.com/kodekloudhub/certified-kubernetes-administrator-course,
`docs/<module>/`), so you can jump straight to it; the KodeKloud site
shows the same order.

Practice tests are not videos: do every practice test even in SKIP
sections, they are the actual prep.

## 01 Introduction: SKIP

Course logistics only.

## 02 Core Concepts: mostly SKIP

- SKIM: Cluster Architecture (02): quick component overview, good
  warm-up
- SKIP: Docker vs ContainerD (03), ETCD for Beginners (04) (see note
  below on crictl), Pods (11), ReplicaSets (14), Deployments (16),
  Namespaces (18), Services (20, 21): this is daily work
- WATCH: ETCD in Kubernetes (05) (feeds the etcd backup/restore exam
  task)
- SKIM: Kube-API-Server (06), Kube-Controller-Manager (07),
  Kube-Scheduler (08), Kubelet (09), Kube-Proxy (10): only for where
  configs/manifests live (/etc/kubernetes/manifests), which matters
  for troubleshooting
- WATCH: Imperative Commands with kubectl (23): speed technique, pays
  for itself in the exam
- Catch-up from the skipped Docker videos: 10 minutes of crictl on any
  node (crictl ps -a, crictl logs)

## 03 Scheduling: half and half

- SKIP: Labels and Selectors (04), Node Selectors (08): daily work
- SKIM: Taints and Tolerations (06), Node Affinity (09), Taints vs
  Node Affinity (11), Resource Limits (12), DaemonSets (14):
  familiar, but exam wants exact syntax from memory
- WATCH: Manual Scheduling (02) (nodeName), Static Pods (16),
  Multiple Schedulers (18), Configuring Schedulers (20): rarely used
  at work, exam favorites

## 04 Logging and Monitoring: SKIM

Short section: Monitor Cluster Components (02), Managing Application
Logs (04). kubectl top needs metrics-server; kubectl logs -f basics.
One pass at 1.5x.

## 05 Application Lifecycle Management: mostly SKIP

- SKIP: Rolling updates and rollback (02), env variables (07),
  ConfigMaps (08), Secrets (10), self-healing (17): daily work
- WATCH: Commands and Arguments in Docker (04) and in Kubernetes
  (05): the ENTRYPOINT/CMD vs command/args mapping is a classic exam
  trip
- SKIM: Multi-container pods (12), design patterns (14), Init
  containers (15)
- Note: the course has no real HPA/autoscaling video; cover workload
  autoscaling from kubernetes.io (it is on the 2025 curriculum)

## 06 Cluster Maintenance: WATCH ALL

The core gap. OS Upgrades (02) (drain/cordon/uncordon), Kubernetes
Software Versions (04), Cluster Upgrade (05), Backup and Restore
Methods (07), Working with ETCDCTL (08). Do both backup-and-restore
practice tests twice.

## 07 Security: WATCH most

- WATCH: TLS in Kubernetes series: TLS Certificates intro (04), TLS
  in Kubernetes (06), Certificate Creation (07), View Certificate
  Details (08); then Certificate API (11), API Groups (15),
  Authorization (16), RBAC (17), Cluster Roles (19), Service
  Accounts (21), Network Policies (27)
- SKIM: Security Primitives (02), Authentication (03), TLS Basics
  (05), kubeconfig (13), Image Security (23), Security Context (25),
  kubectx/kubens (29)
- Cert expiry and openssl x509 inspection show up in troubleshooting
  questions; do not skip the certificate videos

## 08 Storage: WATCH the Kubernetes half

- SKIP: Introduction to Docker Storage (02), Storage in Docker (03),
  Volume Driver Plugins in Docker (04)
- WATCH: CSI (05), Volumes (06), Persistent Volumes (07), PVC (08),
  Using PVC in Pods (09), Storage Class (12)
- Small domain (10%) but easy points; syntax from memory

## 09 Networking: selective

- SKIP: prerequisite videos on switching/routing (02), DNS (03),
  network namespaces (05), Docker networking (06): familiar ground
  (CoreDNS prereq (04) is worth a skim)
- WATCH: Prerequisite CNI (07), Cluster Networking (08), Pod
  Networking (10), CNI in Kubernetes (11), Service Networking (17),
  DNS in Kubernetes (19), CoreDNS in Kubernetes (20), Ingress (22)
  and Ingress Annotations (23)
- SKIP: all weave videos: CNI weave (12), ipam weave (15) and their
  practice tests: Weave is retired and off the exam
- MISSING from the course: Gateway API (GatewayClass, Gateway,
  HTTPRoute). It is on the exam; learn it from kubernetes.io and
  killercoda instead

## 10 Design and Install a Cluster: SKIM

Conceptual: Designing a Cluster (01), Choosing Infrastructure (02),
Configure High Availability (03). Watch ETCD in HA (04) (stacked vs
external topology); skim the rest.

## 11 Install Kubernetes the kubeadm way: WATCH + DO

Watch the intro (01) and the Demo (04), then actually build the
cluster; the course repo's kubeadm-clusters/ guides (virtualbox,
apple-silicon, aws variants) are maintained and walk through it end
to end.

## 12 Troubleshooting: WATCH ALL + DO ALL

Biggest exam domain (30%). Application Failure (02), Control Plane
Failure (04), Worker Node Failure (07), and the network
troubleshooting practice test (10). Do every practice test; log the
interesting ones in 01-troubleshooting/scenarios.md.

## 13 Other Topics: WATCH

JSONPath (01, 02) and Advanced kubectl Commands (03): short, and -o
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
