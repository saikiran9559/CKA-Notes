# KodeKloud course: every lesson, watch or skip

Complete lesson-by-lesson triage of the KodeKloud CKA course as it
appears on learn.kodekloud.com (2025 updated edition: 17 modules,
~305 lessons, ~26h of video). Lesson names below match the site
exactly, in site order. Written for someone who runs Kubernetes daily
but rarely touches the cluster-admin side.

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

- (X) Course Introduction
- (X) Certification
- (X) Discount & Certification Details
- (X) How to Reach Out to KodeKloud and Engage with the Community

## Core Concepts (42)

- (X) Core Concepts - Section Introduction
- (S) Cluster Architecture (component overview warm-up)
- (X) Docker-vs-ContainerD
- (X) A Note on Docker Deprecation (instead: 10 min of crictl on a node)
- (X) ETCD for Beginners
- (W) ETCD in Kubernetes
- (W) ETCD - Commands (Optional) (note: obsolete v2/API-version parts,
  see 02-cluster-architecture/etcd-backup-restore.md)
- (S) Kube API Server / Kube Controller Manager / Kube Scheduler /
  Kubelet / Kube Proxy (five short videos; the exam-relevant part is
  where configs live, see 01-troubleshooting/component-locations.md)
- (X) Pods, Pods With YAML, Demo - Pods With YAML
- (X) Practice Test Introduction (watch once only if the lab UI is new)
- (L) Lab - Pods (+ Lab Solution - Pods)
- (X) ReplicaSets (instead read
  04-workloads-scheduling/replicaset-imperative.md)
- (L) Lab - ReplicaSets (+ Lab Solution - ReplicaSets)
- (X) Deployments
- (S) Certification Tip!
- (L) Lab- Deployments (+ Lab Solution: Deployment)
- (X) Services, Services Cluster IP, Services - Loadbalancer
- (L) Lab - Services (+ Lab Solution: Services)
- (X) Namespaces
- (L) Lab - Namespaces (+ Solution: Namespaces)
- (W) Imperative vs Declarative
- (W) Certification Tips - Imperative Commands With Kubectl
- (W) Kubectl Explain Command
- (L) Lab - Imperative Commands (+ Lab Solution: Imperative Commands)
- (W) Kubectl Apply Command (three-way merge, why not to mix imperative
  edits into applied objects)
- (S) A Quick Reminder
- (S) Notes available at KodeKloud Notes / Reference Notes for lectures
  and labs (bookmark the notes site once)

## Scheduling (38)

- (X) Scheduling - Section Introduction
- (W) Manual Scheduling
- (L) Lab - Manual Scheduling (+ Lab Solution)
- (X) Labels and Selectors
- (L) Lab - Labels and Selectors (+ Lab Solution)
- (S) Taints and Tolerations
- (L) Lab - Taints and Tolerations (+ Lab Solution)
- (X) Node Selectors
- (S) Node Affinity
- (L) Lab - Node Affinity (+ Lab Solution)
- (S) Taints and Tolerations vs Node Affinity
- (S) Resource Requirements
- (S) A Quick Note on editing PODs and Deployments
- (L) Lab - Resource Limits (+ Lab Solution)
- (S) DaemonSets
- (L) Lab - DaemonSets (+ Lab Solution)
- (W) Static Pods
- (L) Lab - Static Pods (+ Lab Solution)
- (W) Priority Classes (new)
- (L) Lab - Priority Classes (new)
- (W) Multiple Schedulers
- (L) Lab - Multiple Schedulers (+ Lab Solution)
- (W) (2025 Updates) Validating and Mutating Admission Controllers
- (L) (2025 Updates) Lab - Validating and Mutating Admission
  Controllers (+ Lab Solution)
- Note: ~5 lessons between Multiple Schedulers and the Admission
  Controllers block (likely the Scheduler Profiles set) fell between
  captured frames; treat anything there as (W) and fix this list while
  watching.

## Logging & Monitoring (7)

- (X) Logging and Monitoring - Section Introduction
- (S) Monitoring Cluster Components
- (L) Lab - Monitoring Cluster Components (+ Lab Solution)
- (S) Managing Application Logs
- (L) Lab - Managing Application Logs (+ Lab Solution: Logging)

## Application Lifecycle Management (34)

- (X) Application Lifecycle Management - Section Introduction
- (X) Rolling Updates and Rollbacks
- (L) Lab - Rolling Updates and Rollbacks (+ Lab Solution)
- (S) Configure Applications
- (W) Commands and Arguments in Docker
- (W) Commands and Arguments in Kubernetes (ENTRYPOINT/CMD vs
  command/args is a classic exam trip)
- (L) Lab - Commands and Arguments (+ Lab Solution)
- (X) Configuring Environment Variables in Applications
- (X) Configuring ConfigMaps in Applications
- (L) Lab - Env Variables (+ Lab Solution)
- (X) Secrets
- (L) Lab - Secrets (+ Lab Solution; "Additional Resource" note: skim)
- (X) Demo: Encrypting Secret Data at Rest (18 min, leans CKS)
- (S) A note on Secrets
- (S) Multi-Container Pods
- (S) Multi-Container Pods Design Patterns
- (L) Lab - Multi Container Pods
- (S) Init Containers
- (L) Lab - Init Containers (+ Lab Solution)
- (S) Self-Healing Applications
- (W) (2025 Updates) Introduction to Autoscaling
- (W) (2025 Updates) Horizontal Pod Autoscaler (HPA)
- (L) Lab - Manual Scaling
- (L) Lab - HPA
- (W) (2025 Updates) In-place Resize of Pods
- (W) (2025 Updates) Vertical Pod Autoscaling (VPA)
- (L) Lab - Install VPA
- (L) Lab - Modifying CPU resources in VPA

## Cluster Maintenance (15): the core gap, everything (W)

- (W) Cluster Maintenance - Section Introduction
- (W) OS Upgrades (drain, cordon, uncordon)
- (L) Lab - OS Upgrades (+ Lab Solution)
- (W) Kubernetes Releases
- (S) References
- (W) Cluster Upgrade Introduction
- (W) Demo - Cluster Upgrade
- (L) Lab - Cluster Upgrade Process (+ Lab Solution)
- (W) Backup and Restore Methods
- (W) Working with ETCDCTL and ETCDUTL (matches
  02-cluster-architecture/etcd-backup-restore.md)
- (L) Lab - Backup and Restore Methods (do this one twice)
- (S) Certification Exam Tip! / References

## Security (44)

- (X) Security - Section Introduction
- (S) Kubernetes Security Primitives
- (S) Authentication
- (W) TLS Introduction
- (S) TLS Basics (20 min; skim unless TLS is shaky)
- (W) TLS in Kubernetes
- (W) TLS in Kubernetes - Certificate Creation
- (W) View Certificate Details (cert expiry shows up in
  troubleshooting questions)
- (S) Certificate Health Check Spreadsheet
- (L) Lab - View Certificate Details (+ Lab Solution)
- (W) Certificates API
- (L) Lab - Certificates API (+ Lab Solution)
- (S) KubeConfig
- (L) Lab - KubeConfig (+ Lab Solution)
- (W) API Groups
- (W) Authorization
- (W) Role-Based Access Controls
- (L) Lab - Role-Based Access Controls (+ the 13:28 walkthrough video)
- (W) Cluster Roles
- (L) Lab - Cluster Roles (+ Lab Solution)
- (W) Service Accounts
- (L) Lab - Service Accounts (+ Lab Solution)
- (S) Image Security
- (L) Lab - Image Security (+ Lab Solution)
- (X) Prerequisite - Security in Docker
- (S) Security Contexts
- (L) Lab - Security Contexts (+ Lab Solution)
- (W) Network Policies
- (W) Developing Network Policies
- (L) Lab - Network Policies (+ Lab Solution)
- (S) Kubectx and Kubens - Command line Utilities
- (W) (2025 Updates) Custom Resource Definition (CRD)
- (L) (2025 Updates) Lab - Custom Resource Definition
- (W) (2025 Updates) Custom Controllers
- (W) (2025 Updates) Operator Framework

## Storage (14)

- (X) Storage - Section Introduction
- (X) Docker Storage - Introduction / Storage in Docker / Volume Driver
  Plugins in Docker
- (W) Container Storage Interface
- (W) Volumes
- (W) Persistent Volumes
- (W) Persistent Volume Claims
- (W) Using PVC in Pods
- (L) Lab - Persistent Volume Claims (+ Lab Solution)
- (W) Storage Class
- (L) Lab - Storage Class (+ Lab Solution)

## Networking (35)

- (X) Networking - Introduction
- (X) Prerequisite Switching, Routing, Gateways CNI in kubernetes
- (X) Prerequisite DNS
- (S) Prerequisite - CoreDNS
- (X) Prerequisite Network Namespaces / FAQ / Prerequisite Docker
  Networking
- (W) Prerequisite CNI
- (W) Cluster Networking
- (W) Important Note about CNI and CKA Exam
- (L) Lab - Explore Environment (+ Lab Solution)
- (W) Pod Networking
- (W) CNI in kubernetes
- (L) Lab - Test CNI (+ Lab Solution - Explore CNI)
- (S) ipam
- (L) Lab - Networking CNIs (new)
- (W) Service Networking
- (L) Lab - Service Networking (+ Lab Solution)
- (W) DNS in kubernetes
- (W) CoreDNS in Kubernetes
- (L) Lab - CoreDNS in Kubernetes (+ Lab Solution - Explore DNS)
- (W) Ingress (22 min but dense)
- (S) Article: Ingress / Ingress - Annotations and rewrite-target
- (L) Lab - CKA - Ingress Networking - 1 (+ Lab Solution)
- (L) Lab - CKA Ingress Networking - 2 (+ Lab Solution)
- (W) (2025 Updates) Introduction to Gateway API
- (W) (2025 Updates) Practical Guide to Gateway API
- (L) (2025 Updates) Lab - Gateway API
- Note: no Weave lessons remain in the site edition; only the old
  GitHub repo still teaches Weave. Nothing to skip anymore.

## Design and Install a Kubernetes Cluster (5)

- (S) Designing a Kubernetes Cluster
- (S) Choosing Kubernetes Infrastructure
- (S) Configuring High Availability
- (W) ETCD in HA (stacked vs external topology)
- (X) Important Update: Kubernetes the Hard Way

## Install "Kubernetes the kubeadm way" (6)

- (W) Deployment With kubeadm - Introduction
- (S) Resources
- (S) Deployment With Kubeadm - Provision VMs With Vagrant (use the
  repo's kubeadm-clusters/ guide for your own machine instead)
- (W) Demo - Deployment With Kubeadm
- (L) Lab - Deploy a Kubernetes Cluster using Kubeadm (+ Lab Solution),
  then ALSO build one for real outside the lab

## Helm Basics (2025 Updates) (11): all new, watch all

- (W) Helm - Introduction
- (W) Installation and Configuration
- (L) Lab: Installing Helm
- (S) A quick note about Helm2 vs Helm3
- (W) Helm Components
- (W) Helm charts
- (W) Working with Helm: basics
- (W) Customizing chart parameters
- (L) Lab: using Helm to deploy a chart
- (W) Lifecycle management with Helm
- (L) Lab: upgrading a helm chart

Helm docs ARE available during the exam (helm.sh/docs).

## Kustomize Basics (2025 Updates) (22): all new, labs matter most

Kustomize docs are NOT available during the exam, so this is the one
new topic to memorize; weight the labs over the videos.

- (W) Kustomize Problem Statement and Ideology
- (W) Kustomize vs Helm
- (W) Installation/Setup
- (W) The kustomization.yaml File
- (W) Kustomize Output
- (W) Kustomize ApiVersion and Kind
- (W) Managing Directories
- (S) Managing Directories Demo
- (L) Lab: Managing Directories(Kustomize)
- (W) Common Transformers
- (W) Image Transformers
- (S) Transformers Demo
- (L) Lab: Transformers
- (W) Patches Intro
- (W) Different Types of Patches
- (W) Patches Dictionary
- (W) Patches List
- (L) Lab: Patches
- (W) Overlays
- (L) Lab: Overlay
- (W) Components
- (L) Lab: Components

## Troubleshooting (12): biggest exam domain, everything (W) + (L)

- (W) Troubleshooting - Section Introduction
- (W) Application Failure
- (L) Lab - Application Failure (+ the 28-min Lab Solution: worth it)
- (W) Control Plane Failure
- (L) Lab - Control Plane Failure (+ Lab Solution)
- (W) Worker Node Failure
- (L) Lab - Worker Node Failure (+ Lab Solutions)
- (W) Network Troubleshooting
- (L) Lab - Troubleshoot Network

Log every scenario that took real debugging in
01-troubleshooting/scenarios.md.

## Other Topics (3)

- (W) Prerequisites - JSON PATH
- (W) JSON Path in Kubernetes
- (L) Lab - JSON Path in Kubernetes (-o jsonpath/custom-columns
  questions are free points)

## Lightning Labs (2)

- (S) Lightning Lab Introduction
- (L) Lightning Lab - 1

## Mock Exams (11): do all, week 3-4, before killer.sh

- (S) Mock Exam - Introduction
- (L) Mock Exam - 1, then (W) Mock Exam-1: Step-by-Step Solutions
- (L) Mock Exam - 2, then (W) Mock Exam-2: Step-by-Step Solutions
- (L) Mock Exam - 3, then (W) Mock Exam-3: Step-by-Step Solutions
- Watch the solution videos even for questions answered correctly;
  they show faster routes.
- (S) What's Next? / All the Best! / Continue Your Preparation with Our
  Ultimate Mock Exam! / Kubernetes Update and Project Videos - Your
  Essential Guide
