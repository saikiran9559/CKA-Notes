# KodeKloud course: watch or skip

Triage of the KodeKloud CKA course for someone who runs Kubernetes
daily but rarely touches the cluster-admin side. Three levels: WATCH
(real gap), SKIM (know it, verify exam-level details at 1.5x-2x),
SKIP (daily routine or obsolete).

This follows the course as it appears on learn.kodekloud.com (2025
updated edition, 17 modules, ~305 lessons including labs). The site's
lesson list is unnumbered and interleaves labs with videos, so find
lessons by module + title. Important: the course's companion GitHub
repo (kodekloudhub/certified-kubernetes-administrator-course) has NOT
caught up with the 2025 update; it is still useful for the
kubeadm-clusters/ setup guides, but it has no notes for Gateway API,
Helm, Kustomize, autoscaling, or admission controllers. The site
course covers all of these in lessons marked "(2025 Updates)": treat
every such lesson as WATCH, they map one-to-one to the new exam
topics.

Labs are not videos: do every lab even in SKIP modules, they are the
actual prep.

## Introduction: SKIP

Course logistics only.

## Core Concepts: mostly SKIP

- SKIM: Cluster Architecture: quick component overview, good warm-up
- SKIP: Docker vs ContainerD, ETCD for Beginners (see note below on
  crictl), Pods, Pods with YAML, ReplicaSets, Deployments,
  Namespaces, Services: this is daily work
- WATCH: ETCD in Kubernetes and the ETCD Commands note (feeds the
  etcd backup/restore exam task)
- SKIM: Kube API Server, Kube Controller Manager, Kube Scheduler,
  Kubelet, Kube Proxy: only for where configs/manifests live
  (/etc/kubernetes/manifests), which matters for troubleshooting
- WATCH: Certification Tips - Imperative Commands with kubectl,
  Kubectl Explain Command, Kubectl Apply Command: speed technique,
  pays for itself in the exam
- Catch-up from the skipped Docker videos: 10 minutes of crictl on
  any node (crictl ps -a, crictl logs)

## Scheduling: half and half

- SKIP: Labels and Selectors, Node Selectors: daily work
- SKIM: Taints and Tolerations, Node Affinity, Resource Limits,
  DaemonSets: familiar, but exam wants exact syntax from memory
- WATCH: Manual Scheduling (nodeName), Static Pods, Multiple
  Schedulers, Configuring Schedulers: rarely used at work, exam
  favorites
- WATCH: (2025 Updates) Validating and Mutating Admission Controllers
  plus its lab: new material added for the current exam

## Logging & Monitoring: SKIM

Short module (7 lessons). kubectl top needs metrics-server; kubectl
logs -f basics. One pass at 1.5x.

## Application Lifecycle Management: mostly SKIP

- SKIP: Rolling updates and rollback, env variables, ConfigMaps,
  Secrets, self-healing: daily work
- WATCH: Commands and Arguments (Docker and Kubernetes): the
  ENTRYPOINT/CMD vs command/args mapping is a classic exam trip
- WATCH: (2025 Updates) Introduction to Autoscaling and Horizontal
  Pod Autoscaler (HPA) plus the scaling labs: on the current
  curriculum
- SKIM: Multi-container pods, design patterns, Init containers;
  Demo: Encrypting Secret Data at Rest is optional (leans CKS)

## Cluster Maintenance: WATCH ALL

The core gap. OS Upgrades (drain/cordon/uncordon), Kubernetes
Software Versions, Cluster Upgrade Process, Backup and Restore
Methods, and Working with ETCDCTL and ETCDUTL (updated for etcdutl,
matching the current restore flow). Do the backup-and-restore lab
twice.

## Security: WATCH most

Big module (44 lessons).

- WATCH: TLS Introduction through Certificate Creation and View
  Certificate Details; then Certificates API, API Groups,
  Authorization, RBAC, Cluster Roles, Service Accounts, Network
  Policies and Developing Network Policies
- SKIM: Security Primitives, Authentication, TLS Basics, kubeconfig,
  Image Security, Security in Docker prerequisite, Security Contexts,
  kubectx/kubens
- Cert expiry and openssl x509 inspection show up in troubleshooting
  questions; do not skip the certificate videos

## Storage: WATCH the Kubernetes half

- SKIP: the Docker storage prerequisites
- WATCH: CSI, Volumes, Persistent Volumes, PVC, Using PVC in Pods,
  Storage Class
- Small domain (10%) but easy points; syntax from memory

## Networking: selective

Big module (35 lessons).

- SKIP: the prerequisite videos (switching/routing, DNS, network
  namespaces, Docker networking): familiar ground (the CoreDNS
  prerequisite is worth a skim)
- WATCH: Cluster Networking, Pod Networking, CNI in Kubernetes,
  Service Networking, DNS in Kubernetes, CoreDNS in Kubernetes,
  Ingress and both CKA Ingress labs
- WATCH: (2025 Updates) Introduction to Gateway API, Practical Guide
  to Gateway API, and the Gateway API lab: new exam topic
- SKIP: any Weave-specific CNI lessons if present: Weave is retired
  and off the exam

## Design and Install a Kubernetes Cluster: SKIM

Conceptual (5 lessons). Watch ETCD in HA (stacked vs external
topology); skim the rest.

## Install Kubernetes the kubeadm way: WATCH + DO

Watch the demo, then actually build the cluster; the companion repo's
kubeadm-clusters/ guides (virtualbox, apple-silicon, aws variants)
are maintained and walk through it end to end.

## Helm Basics (2025 Updates): WATCH ALL

New module for the current exam: Helm charts, Working with Helm
basics, Customizing chart parameters, Lifecycle management with Helm,
plus the deploy and upgrade labs. Helm docs ARE available during the
exam (helm.sh/docs).

## Kustomize Basics (2025 Updates): WATCH ALL

New module (22 lessons): problem statement, Kustomize vs Helm, the
kustomization.yaml file, transformers, patches, overlays, components,
with labs. Extra weight here: the Kustomize docs are NOT available
during the exam, so this is the one new topic that must be memorized,
labs matter more than the videos.

## Troubleshooting: WATCH ALL + DO ALL

Biggest exam domain (30%), 12 lessons: Application Failure, Control
Plane Failure, Worker Node Failure with their labs and long-form lab
solutions. Do every lab; log the interesting ones in
01-troubleshooting/scenarios.md.

## Mock Exams: DO ALL

Mock Exams 1-3, each with a step-by-step solutions video. Schedule
them in week 3-4 before killer.sh; watch the solution videos even for
questions answered correctly, they show faster routes.

## Gaps the course still has

CRDs and operators get little coverage even in the 2025 edition;
cover them from kubernetes.io docs and killercoda scenarios.
