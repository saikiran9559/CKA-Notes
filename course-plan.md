# KodeKloud course: every lesson, watch or skip

Complete lesson-by-lesson triage of the KodeKloud CKA course as it
appears on learn.kodekloud.com (2025 updated edition: 17 modules,
~305 lessons, ~26h of video). Lesson names below match the site
exactly, in site order. Written for someone who runs Kubernetes daily
but rarely touches the cluster-admin side. Each lesson carries a short
note on what it covers and why it got its marker.

Markers:

- **(W)** watch (real gap or exam favorite)
- **(S)** skim at 1.5x-2x (familiar; verifying exam-level details)
- **(X)** skip (daily routine, obsolete, or logistics)
- **(L)** lab: DO IT, whatever the module. Labs are the actual prep.
  Watch a "Lab Solution" video only when the lab hurt; they are long.

Lessons tagged "(2025 Updates)" map straight to new exam topics:
never skip those. The course's companion GitHub repo has no notes for
any 2025 lesson; its value is the kubeadm-clusters/ setup guides.

## Introduction (4)

- (X) Course Introduction: course tour, no content
- (X) Certification: what the CKA is; you already know
- (X) Discount & Certification Details: coupon logistics
- (X) How to Reach Out to KodeKloud and Engage with the Community:
  community links

## Core Concepts (42)

- (X) Core Concepts - Section Introduction: agenda only
- (S) Cluster Architecture: all components on one diagram (ships
  analogy); good warm-up, pairs with
  02-cluster-architecture/01-components.md
- (X) Docker-vs-ContainerD: history of dockershim; not on the exam
- (X) A Note on Docker Deprecation: same topic, article form; the
  useful residue is crictl, drill it on a node instead
- (X) ETCD for Beginners: what a key-value store is
- (W) ETCD in Kubernetes: what etcd stores and how the apiserver uses
  it; foundation for the backup/restore exam task
- (W) ETCD - Commands (Optional): etcdctl basics; v2/API-version parts
  are obsolete, read 02-cluster-architecture/02-etcd-backup-restore.md
  alongside
- (S) Kube API Server / Kube Controller Manager / Kube Scheduler /
  Kubelet / Kube Proxy: five short what-does-it-do videos; the
  exam-relevant part is where configs live, see
  01-troubleshooting/01-component-locations.md
- (X) Pods: what a pod is; daily work
- (X) Pods With YAML: writing a pod manifest by hand; daily work
- (X) Demo - Pods With YAML: same, as a demo
- (X) Practice Test Introduction: how the lab UI works; watch once
  only if the KodeKloud lab interface is new to you
- (L) Lab - Pods (+ Lab Solution - Pods): first speed drill
- (X) ReplicaSets: RS vs RC theory; instead read
  04-workloads-scheduling/02-replicaset-imperative.md for the exam angle
- (L) Lab - ReplicaSets (+ Lab Solution - ReplicaSets): includes the
  classic selector/label mismatch fix
- (X) Deployments: deploy > RS > pod hierarchy; daily work
- (S) Certification Tip!: short exam-technique article
- (L) Lab- Deployments (+ Lab Solution: Deployment): imperative create
  practice
- (X) Services: NodePort/ClusterIP theory; daily work
- (X) Services Cluster IP: ClusterIP specifics; daily work
- (X) Services - Loadbalancer: cloud LB type; daily work
- (L) Lab - Services (+ Lab Solution: Services): expose drills;
  remember `--name=<svc-name>` semantics from the cheatsheet
- (X) Namespaces: what namespaces are; daily work (the DNS short-form
  trick lives in 03-services-networking/01-service-dns.md)
- (L) Lab - Namespaces (+ Solution: Namespaces): -n habits
- (W) Imperative vs Declarative: when to run vs when to write YAML;
  frames the whole exam speed strategy
- (W) Certification Tips - Imperative Commands With Kubectl: the $do
  workflow this repo's cheatsheet is built on
- (W) Kubectl Explain Command: field docs without the browser
- (L) Lab - Imperative Commands (+ Lab Solution: Imperative
  Commands): the highest-value lab in the module
- (W) Kubectl Apply Command: three-way merge and why mixing imperative
  edits into applied objects causes drift
- (S) A Quick Reminder: one-minute recap article
- (S) Notes available at KodeKloud Notes / Reference Notes for
  lectures and labs: bookmark the notes site once

## Scheduling (38)

- (X) Scheduling - Section Introduction: agenda only
- (W) Manual Scheduling: nodeName, scheduling a pod when the
  scheduler is down; classic troubleshooting-crossover question
- (L) Lab - Manual Scheduling (+ Lab Solution)
- (S) Labels and Selectors: familiar, but worth one pass for the
  exam-level details (matchLabels vs matchExpressions, --selector
  query syntax)
- (L) Lab - Labels and Selectors (+ Lab Solution): selector query
  syntax speed
- (S) Taints and Tolerations: familiar concept; verify exact
  taint-effect names and toleration YAML from memory
- (L) Lab - Taints and Tolerations (+ Lab Solution)
- (X) Node Selectors: nodeSelector one-liner; daily work
- (S) Node Affinity: requiredDuringScheduling... operators; the YAML
  is long enough to deserve one skim
- (L) Lab - Node Affinity (+ Lab Solution)
- (S) Taints and Tolerations vs Node Affinity: when to combine both;
  two-minute decision rule
- (S) Resource Requirements: requests vs limits behavior; verify
  OOMKill vs throttle details
- (S) A Quick Note on editing PODs and Deployments: which pod fields
  are editable live; pairs with the cheatsheet's editing section
- (L) Lab - Resource Limits (+ Lab Solution)
- (S) DaemonSets: one-per-node controller; familiar from monitoring
  agents
- (L) Lab - DaemonSets (+ Lab Solution)
- (W) Static Pods: kubelet-managed pods from /etc/kubernetes/manifests;
  underpins every control plane troubleshooting question
- (L) Lab - Static Pods (+ Lab Solution): find-the-manifest drills
- (W) Priority Classes (new): PriorityClass objects and preemption;
  newer addition, low daily exposure
- (L) Lab - Priority Classes (new)
- (W) Multiple Schedulers: deploying a second scheduler and pointing
  pods at it; pure exam material, nobody does this daily
- (L) Lab - Multiple Schedulers (+ Lab Solution)
- (W) (2025 Updates) Validating and Mutating Admission Controllers:
  what admission controllers do and enabling them on the apiserver
- (L) (2025 Updates) Lab - Validating and Mutating Admission
  Controllers (+ Lab Solution)
- Note: ~5 lessons between Multiple Schedulers and the Admission
  Controllers block (likely the Scheduler Profiles set) fell between
  captured frames; treat anything there as (W) and fix this list
  while watching.

## Logging & Monitoring (7)

- (X) Logging and Monitoring - Section Introduction: agenda only
- (S) Monitoring Cluster Components: metrics-server and kubectl top;
  small but examable
- (L) Lab - Monitoring Cluster Components (+ Lab Solution)
- (S) Managing Application Logs: kubectl logs flags; familiar
- (L) Lab - Managing Application Logs (+ Lab Solution: Logging)

## Application Lifecycle Management (34)

- (X) Application Lifecycle Management - Section Introduction: agenda
- (X) Rolling Updates and Rollbacks: rollout/undo; daily work
- (L) Lab - Rolling Updates and Rollbacks (+ Lab Solution): rollout
  status/history command speed
- (S) Configure Applications: article stitching the config topics
- (W) Commands and Arguments in Docker: ENTRYPOINT vs CMD ground truth
- (W) Commands and Arguments in Kubernetes: how command/args override
  them; classic exam trip, worth both videos
- (L) Lab - Commands and Arguments (+ Lab Solution)
- (X) Configuring Environment Variables in Applications: env basics;
  daily work
- (X) Configuring ConfigMaps in Applications: CM mounting; daily work
- (L) Lab - Env Variables (+ Lab Solution): every mount variant once
- (X) Secrets: secret basics; daily work
- (L) Lab - Secrets (+ Lab Solution; the "Additional Resource" note:
  skim): base64 handling speed
- (X) Demo: Encrypting Secret Data at Rest: 18 min of
  EncryptionConfiguration; CKS territory
- (S) A note on Secrets: secrets-are-not-encrypted caveats
- (S) Multi-Container Pods: sidecar basics; familiar
- (S) Multi-Container Pods Design Patterns: sidecar/adapter/ambassador
  naming; occasionally quizzed
- (L) Lab - Multi Container Pods
- (S) Init Containers: ordering and restart semantics
- (L) Lab - Init Containers (+ Lab Solution)
- (S) Self-Healing Applications: short article on probes/restarts
- (W) (2025 Updates) Introduction to Autoscaling: scaling taxonomy,
  manual vs HPA vs VPA; new exam topic
- (W) (2025 Updates) Horizontal Pod Autoscaler (HPA): HPA object,
  metrics source, kubectl autoscale
- (L) Lab - Manual Scaling
- (L) Lab - HPA
- (W) (2025 Updates) In-place Resize of Pods: resizing requests/limits
  without restart; brand new, nobody has habits here
- (W) (2025 Updates) Vertical Pod Autoscaling (VPA): VPA modes and
  when it evicts; new exam topic
- (L) Lab - Install VPA
- (L) Lab - Modifying CPU resources in VPA

## Cluster Maintenance (15): the core gap, everything (W)

- (W) Cluster Maintenance - Section Introduction: maps the module
- (W) OS Upgrades: drain, cordon, uncordon and pod eviction behavior
- (L) Lab - OS Upgrades (+ Lab Solution)
- (W) Kubernetes Releases: version skew policy between components
- (S) References: link list
- (W) Cluster Upgrade Introduction: kubeadm upgrade plan/apply flow,
  control plane first then workers
- (W) Demo - Cluster Upgrade: the full upgrade end to end; watch
  before attempting the lab
- (L) Lab - Cluster Upgrade Process (+ Lab Solution): the heaviest
  weighted task type on the exam
- (W) Backup and Restore Methods: what to back up and why etcd is the
  answer
- (W) Working with ETCDCTL and ETCDUTL: snapshot save/restore with TLS
  flags; matches 02-cluster-architecture/02-etcd-backup-restore.md
- (L) Lab - Backup and Restore Methods: do this one twice
- (S) Certification Exam Tip! / References: short articles

## Security (44)

- (X) Security - Section Introduction: agenda only
- (S) Kubernetes Security Primitives: authn/authz overview
- (S) Authentication: users vs service accounts, auth methods
- (W) TLS Introduction: frames the certificate chapter
- (S) TLS Basics: 20 min of what-is-TLS; skim unless TLS is shaky
- (W) TLS in Kubernetes: which component talks TLS to which, cert
  pairs everywhere
- (W) TLS in Kubernetes - Certificate Creation: generating certs with
  openssl; feeds cert troubleshooting
- (W) View Certificate Details: reading cert expiry/subject with
  openssl x509; shows up inside troubleshooting questions
- (S) Certificate Health Check Spreadsheet: checklist artifact
- (L) Lab - View Certificate Details (+ Lab Solution): broken-cert
  hunting
- (W) Certificates API: CertificateSigningRequest approve/deny flow
- (L) Lab - Certificates API (+ Lab Solution)
- (S) KubeConfig: contexts/clusters/users file anatomy; familiar but
  verify the flag names
- (L) Lab - KubeConfig (+ Lab Solution)
- (W) API Groups: core vs named groups; underpins RBAC and the
  apiVersion traps
- (W) Authorization: RBAC vs ABAC vs Node vs Webhook,
  the authorization-mode flag
- (W) Role-Based Access Controls: Role/RoleBinding YAML and
  kubectl auth can-i
- (L) Lab - Role-Based Access Controls (+ the 13:28 walkthrough
  video)
- (W) Cluster Roles: cluster-scoped vs namespaced permissions
- (L) Lab - Cluster Roles (+ Lab Solution)
- (W) Service Accounts: SA tokens, mounting, binding to workloads;
  changed a lot since 1.24, worth a fresh watch
- (L) Lab - Service Accounts (+ Lab Solution)
- (S) Image Security: private registry imagePullSecrets
- (L) Lab - Image Security (+ Lab Solution)
- (X) Prerequisite - Security in Docker: Docker-era capabilities
  recap; skip
- (S) Security Contexts: runAsUser/capabilities YAML placement (pod vs
  container level)
- (L) Lab - Security Contexts (+ Lab Solution)
- (W) Network Policies: ingress/egress rules, default deny
- (W) Developing Network Policies: building a policy step by step;
  where the selector logic clicks
- (L) Lab - Network Policies (+ Lab Solution)
- (S) Kubectx and Kubens - Command line Utilities: tools you already
  emulate with the kns alias
- (W) (2025 Updates) Custom Resource Definition (CRD): defining CRDs
  and instances; new exam topic
- (L) (2025 Updates) Lab - Custom Resource Definition
- (W) (2025 Updates) Custom Controllers: how controllers reconcile
  CRs; context for operators
- (W) (2025 Updates) Operator Framework: operators = CRDs +
  controllers; installing from OperatorHub

## Storage (14)

- (X) Storage - Section Introduction: agenda only
- (X) Docker Storage - Introduction / Storage in Docker / Volume
  Driver Plugins in Docker: Docker layered-fs history; not on the
  exam
- (W) Container Storage Interface: what CSI is and the driver
  contract; extension-interface exam topic
- (W) Volumes: volume types and hostPath basics
- (W) Persistent Volumes: PV YAML, capacity, access modes
- (W) Persistent Volume Claims: claim/bind lifecycle and reclaim
  policies
- (W) Using PVC in Pods: wiring claims into pod specs
- (L) Lab - Persistent Volume Claims (+ Lab Solution): the standard
  storage exam task
- (W) Storage Class: dynamic provisioning, volumeBindingMode
- (L) Lab - Storage Class (+ Lab Solution)

## Networking (35)

- (X) Networking - Introduction: agenda only
- (X) Prerequisite Switching, Routing, Gateways CNI in kubernetes:
  L2/L3 basics; familiar ground
- (X) Prerequisite DNS: general DNS; familiar ground
- (S) Prerequisite - CoreDNS: CoreDNS as a standalone; useful before
  the in-cluster videos
- (X) Prerequisite Network Namespaces / FAQ / Prerequisite Docker
  Networking: Linux netns and docker0 internals; familiar ground
- (W) Prerequisite CNI: the CNI spec and plugin contract
- (W) Cluster Networking: required node ports/IPs; exam asks "which
  port does X listen on"
- (W) Important Note about CNI and CKA Exam: which CNI the exam
  environment uses; read before the labs
- (L) Lab - Explore Environment (+ Lab Solution): interface/port
  spelunking
- (W) Pod Networking: the pod-network model and routes across nodes
- (W) CNI in kubernetes: where CNI configs live
  (/etc/cni/net.d, /opt/cni/bin); troubleshooting staple
- (L) Lab - Test CNI (+ Lab Solution - Explore CNI)
- (S) ipam: how CNI assigns IPs; short
- (L) Lab - Networking CNIs (new)
- (W) Service Networking: ClusterIP ranges, kube-proxy iptables/ipvs
  rules
- (L) Lab - Service Networking (+ Lab Solution)
- (W) DNS in kubernetes: the record shapes; pairs with
  03-services-networking/01-service-dns.md
- (W) CoreDNS in Kubernetes: Corefile, the kube-dns Service, pod
  resolv.conf wiring
- (L) Lab - CoreDNS in Kubernetes (+ Lab Solution - Explore DNS)
- (W) Ingress: 22 min but dense; controller vs resource, paths and
  hosts
- (S) Article: Ingress / Ingress - Annotations and rewrite-target:
  the rewrite-target annotation the labs rely on
- (L) Lab - CKA - Ingress Networking - 1 (+ Lab Solution)
- (L) Lab - CKA Ingress Networking - 2 (+ Lab Solution)
- (W) (2025 Updates) Introduction to Gateway API: GatewayClass /
  Gateway / HTTPRoute model; new exam topic
- (W) (2025 Updates) Practical Guide to Gateway API: writing the
  actual resources
- (L) (2025 Updates) Lab - Gateway API
- Note: no Weave lessons remain in the site edition; only the old
  GitHub repo still teaches Weave. Nothing to skip anymore.

## Design and Install a Kubernetes Cluster (5)

- (S) Designing a Kubernetes Cluster: sizing and topology choices;
  conceptual
- (S) Choosing Kubernetes Infrastructure: managed vs self-hosted
  landscape; conceptual
- (S) Configuring High Availability: multi-master, LB in front of
  apiservers
- (W) ETCD in HA: stacked vs external etcd topology and quorum math;
  the examable part of this module
- (X) Important Update: Kubernetes the Hard Way: pointer article

## Install "Kubernetes the kubeadm way" (6)

- (W) Deployment With kubeadm - Introduction: the init/join phases at
  a glance
- (S) Resources: link list
- (S) Deployment With Kubeadm - Provision VMs With Vagrant: VM setup;
  use the course repo's kubeadm-clusters/ guide for your own machine
  instead
- (W) Demo - Deployment With Kubeadm: full init/join walkthrough;
  watch before building
- (L) Lab - Deploy a Kubernetes Cluster using Kubeadm (+ Lab
  Solution): then ALSO build one for real outside the lab

## Helm Basics (2025 Updates) (11): all new, watch all

- (W) Helm - Introduction: why Helm exists, charts vs releases
- (W) Installation and Configuration: installing the helm CLI
- (L) Lab: Installing Helm
- (S) A quick note about Helm2 vs Helm3: history; only the
  no-more-tiller takeaway matters
- (W) Helm Components: chart structure, values, templates, repos
- (W) Helm charts: anatomy of a chart in detail
- (W) Working with Helm: basics: search/install/list/uninstall flow
- (W) Customizing chart parameters: --set vs --values; the examable
  bit
- (L) Lab: using Helm to deploy a chart
- (W) Lifecycle management with Helm: upgrade/rollback/history
- (L) Lab: upgrading a helm chart

Helm docs ARE available during the exam (helm.sh/docs).

## Kustomize Basics (2025 Updates) (22): all new, labs matter most

Kustomize docs are NOT available during the exam, so this is the one
new topic to memorize; weight the labs over the videos.

- (W) Kustomize Problem Statement and Ideology: why not plain YAML or
  Helm
- (W) Kustomize vs Helm: templating vs patching; pick-the-tool
  framing
- (W) Installation/Setup: kustomize vs kubectl -k
- (W) The kustomization.yaml File: the file the whole exam topic
  revolves around
- (W) Kustomize Output: build output and applying it
- (W) Kustomize ApiVersion and Kind: the two header fields; 22
  seconds
- (W) Managing Directories: base/ and per-env directory layout
- (S) Managing Directories Demo: same content as a demo
- (L) Lab: Managing Directories(Kustomize)
- (W) Common Transformers: namePrefix, namespace, commonLabels
- (W) Image Transformers: overriding image name/tag
- (S) Transformers Demo: same content as a demo
- (L) Lab: Transformers
- (W) Patches Intro: strategic merge vs JSON6902
- (W) Different Types of Patches: patch targets and syntax
- (W) Patches Dictionary: patching map fields
- (W) Patches List: patching list entries (the fiddly one)
- (L) Lab: Patches
- (W) Overlays: per-environment overrides on a base
- (L) Lab: Overlay
- (W) Components: reusable opt-in pieces
- (L) Lab: Components

## Troubleshooting (12): biggest exam domain, everything (W) + (L)

- (W) Troubleshooting - Section Introduction: the failure categories
- (W) Application Failure: tracing user -> svc -> pod -> db; the
  method
- (L) Lab - Application Failure (+ the 28-min Lab Solution: worth
  watching in full once)
- (W) Control Plane Failure: dead scheduler/controller-manager;
  static pod manifests as the fix surface
- (L) Lab - Control Plane Failure (+ Lab Solution)
- (W) Worker Node Failure: NotReady nodes, kubelet certs/config,
  journalctl
- (L) Lab - Worker Node Failure (+ Lab Solutions)
- (W) Network Troubleshooting: CNI/CoreDNS/kube-proxy failure hunting
- (L) Lab - Troubleshoot Network

Log every scenario that took real debugging in
01-troubleshooting/02-scenarios.md.

## Other Topics (3)

- (W) Prerequisites - JSON PATH: jsonpath syntax primer
- (W) JSON Path in Kubernetes: -o jsonpath, custom-columns, sort-by;
  free exam points
- (L) Lab - JSON Path in Kubernetes

## Lightning Labs (2)

- (S) Lightning Lab Introduction: format explainer
- (L) Lightning Lab - 1: timed mixed drill; good week-3 checkpoint

## Mock Exams (11): do all, week 3-4, before killer.sh

- (S) Mock Exam - Introduction: format explainer
- (L) Mock Exam - 1, then (W) Mock Exam-1: Step-by-Step Solutions
- (L) Mock Exam - 2, then (W) Mock Exam-2: Step-by-Step Solutions
- (L) Mock Exam - 3, then (W) Mock Exam-3: Step-by-Step Solutions
- Watch the solution videos even for questions answered correctly;
  they show faster routes.
- (S) What's Next? / All the Best! / Continue Your Preparation with
  Our Ultimate Mock Exam! / Kubernetes Update and Project Videos -
  Your Essential Guide: wrap-up articles and the ultimate-mock
  pointer
