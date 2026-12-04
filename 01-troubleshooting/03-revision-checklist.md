# Section 1 revision: Troubleshooting (30%, biggest domain)

Written 2026-11-28 for the Dec 3rd exam. Work top to bottom; the
KodeKloud items are the exact lesson/lab names from the course (full
triage in [../course-plan.md](../course-plan.md)). Labs beat videos:
rewatch a video only if its lab hurts.

## Topics to check (the five exam buckets)

### 1. Application failure (user -> svc -> pod -> db tracing)

- [ ] Trace method: check Service name/port, then endpoints, then pod
  status/logs, then env vars pointing at the next hop (db host, port)
- [ ] `Endpoints: <none>` = selector mismatch; endpoints present but
  no reply = wrong targetPort (see
  [../03-services-networking/02-service-types-and-ports.md](../03-services-networking/02-service-types-and-ports.md))
- [ ] Pod states cold: CrashLoopBackOff vs ImagePullBackOff vs
  Pending vs OOMKilled, and which command diagnoses each

### 2. Control plane failure

- [ ] Component locations table from memory:
  [01-component-locations.md](01-component-locations.md)
- [ ] Broken scheduler/controller-manager: edit the static pod
  manifest in `/etc/kubernetes/manifests/`, kubelet restarts it
- [ ] Apiserver down (kubectl dead): `crictl ps -a`, `crictl logs`,
  `journalctl -u kubelet` from the node
- [ ] Classic planted bugs: typo in the manifest command, wrong
  image tag, wrong cert path or host path in a volume mount

### 3. Worker node failure (NotReady)

- [ ] Order: `k describe node` conditions, then ssh in,
  `systemctl status kubelet`, `journalctl -u kubelet`,
  `systemctl restart kubelet`
- [ ] Kubelet config spots: `/var/lib/kubelet/config.yaml` (wrong CA
  file name trap) and `/etc/kubernetes/kubelet.conf` (wrong
  apiserver port trap)
- [ ] Cert expiry check: `openssl x509 -in <cert> -noout -dates`

### 4. Networking issues (CNI, CoreDNS, kube-proxy)

- [ ] CNI configs live in `/etc/cni/net.d`, binaries in
  `/opt/cni/bin`; missing CNI = pods stuck ContainerCreating
- [ ] CoreDNS: Deployment + coredns ConfigMap (Corefile) in
  kube-system; test with a dnsutils pod and `nslookup kubernetes`
- [ ] kube-proxy: DaemonSet in kube-system; its ConfigMap; verify a
  Service made it into iptables (`iptables-save | grep <svc-name>`,
  see
  [../03-services-networking/02-service-types-and-ports.md](../03-services-networking/02-service-types-and-ports.md))
- [ ] DNS record shapes:
  [../03-services-networking/01-service-dns.md](../03-services-networking/01-service-dns.md)

### 5. Logs and monitoring

- [ ] `k logs` flags: `-p` (previous container), `-f`, `-c` for
  multi-container pods, `--all-containers`
- [ ] `k top node` / `k top pod` need metrics-server; `--sort-by`
  variants
- [ ] Node-level: `crictl ps/logs` and `journalctl -u kubelet`

## KodeKloud: videos and labs for this revision

Core module (Troubleshooting, 12 lessons), do ALL of it:

- [ ] (W) Troubleshooting - Section Introduction
- [ ] (W) Application Failure + (L) Lab - Application Failure (the
  28-min Lab Solution video is worth one full watch)
- [ ] (W) Control Plane Failure + (L) Lab - Control Plane Failure
- [ ] (W) Worker Node Failure + (L) Lab - Worker Node Failure
- [ ] (W) Network Troubleshooting + (L) Lab - Troubleshoot Network

Crossover lessons that feed this domain (skip if already done once
and it felt easy):

- [ ] (W) Static Pods + (L) Lab - Static Pods (Scheduling module):
  underpins every control plane question
- [ ] (W) Manual Scheduling + (L) Lab (Scheduling module): schedule a
  pod with nodeName when the scheduler is dead
- [ ] (S) Monitoring Cluster Components + (L) Lab, (S) Managing
  Application Logs + (L) Lab (Logging & Monitoring module)
- [ ] (W) CNI in kubernetes + (L) Lab - Test CNI (Networking module)
- [ ] (W) CoreDNS in Kubernetes + (L) Lab - CoreDNS in Kubernetes
  (Networking module)
- [ ] (W) Service Networking + (L) Lab - Service Networking
  (Networking module): kube-proxy iptables rules
- [ ] (W) View Certificate Details + (L) Lab (Security module):
  broken-cert hunting inside troubleshooting questions

## Practice question sources (application failure and friends)

Broken-environment drills, run on a free KillerCoda playground:

- https://github.com/test-cve/cka-practice-questions : each
  troubleshooting question ships a setup.sh that breaks the cluster
  (CrashLoopBackOff, svc not routing, NotReady node, Pending pod,
  corrupted CoreDNS ConfigMap, broken SA permissions)
- https://github.com/KKK3162/cka : auto-checked scenario bank,
  supports troubleshooting-only sessions
- https://github.com/norbutlepcha25/CKA-Killercoda-Labs : 31
  exercises + 2 timed mocks with checkers
- KillerCoda CKA scenarios: the old killer-shell-cka page moved;
  browse https://killercoda.com/kim-wuestkamp or search "CKA" on
  killercoda.com

Docs allowed in the exam; know where these live, they ARE the
answer sheet for application-failure questions:

- https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
- https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
- https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/

## Done when

You can run the four lab types (app, control plane, worker node,
network) without looking anything up, and each fix lands in under
~7 minutes. Log anything that took real debugging in
[02-scenarios.md](02-scenarios.md).
