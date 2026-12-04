# The kubelet: config layers and troubleshooting

When it shows up: NotReady nodes, static pods misbehaving, "where
does the kubelet read X from", or any task that ends with
`systemctl restart kubelet`. The kubelet is the only component
running as a systemd service, not a pod, which is why its tooling
is systemctl/journalctl instead of kubectl.

## The five places its configuration lives

Triage order: `ps aux | grep kubelet` FIRST; it shows the effective
command line and proves which files are in play.

| Layer | File / command | What lives there |
|---|---|---|
| main config | `/var/lib/kubelet/config.yaml` | KubeletConfiguration: staticPodPath, clientCAFile, clusterDNS/Domain, eviction thresholds |
| launch flags | `systemctl cat kubelet` | the unit + kubeadm drop-in (10-kubeadm.conf) wiring in env files: `/var/lib/kubelet/kubeadm-flags.env`, `/etc/default/kubelet` |
| identity | `/etc/kubernetes/kubelet.conf` | its kubeconfig: apiserver URL + client cert refs |
| live state | `kubectl get --raw "/api/v1/nodes/<node>/proxy/configz"` | what the RUNNING kubelet uses, defaults filled in; settles "file edited but never restarted" |
| cluster template | `kubectl get cm kubelet-config -n kube-system` | kubeadm's seed for config.yaml at join/upgrade; read, rarely edit |

Precedence: flags override the config file. NOTHING applies until
`systemctl restart kubelet`. `daemon-reload` only when the unit or
drop-ins changed, never for config.yaml edits.

## The NotReady drill (the exam's favorite node task)

From the control plane: `k describe no <node>`, read Conditions.

- `Ready: Unknown`, "Kubelet stopped posting node status" = the
  kubelet is SILENT; the problem is on the node, ssh in.
- `Ready: False` + a named reason (DiskPressure etc) = kubelet
  alive and the reason IS the fix.

On the node:

```sh
systemctl status kubelet     # the fork:
# inactive (dead)            -> just start + enable it
# activating (auto-restart)  -> CRASH LOOP: there is an error to read
# active (running)           -> kubelet fine; suspect certs/network to apiserver
sudo systemctl start kubelet && sudo systemctl enable kubelet
journalctl -u kubelet --no-pager | tail -30     # the crash reason
```

Crash signatures -> fix surface:

- "failed to load Kubelet config" / missing CA file ->
  `/var/lib/kubelet/config.yaml` (classic planted typo:
  clientCAFile pointing at a wrong .crt name)
- "dial tcp ... connection refused" toward the apiserver -> wrong
  server/port in `/etc/kubernetes/kubelet.conf`
- certificate expiry wording -> [08-certificates.md](08-certificates.md)

Verify from the control plane after: `k get no` flips Ready in
~10-30s.

## What the kubelet owns (so you know what breaks with it)

Static pods (reads staticPodPath, runs them, pushes mirror pods),
probes (it is the only client of your liveness/readiness
endpoints), node status + Lease heartbeats, and driving the
container runtime over CRI. Kubelet down = node Unknown, static
pods unmanaged, probes stop, but RUNNING containers keep running;
that split explains most "node dead but app alive" puzzles.

Static pod not appearing at all? That ladder (wrong dir, rejected
YAML, journal-only errors) lives in
[../04-workloads-scheduling/05-static-pods.md](../04-workloads-scheduling/05-static-pods.md)
and is drilled in practice/static-pods/.

## journalctl, the five forms you actually use

```sh
journalctl -u kubelet --no-pager | tail -30   # recent, non-interactive
journalctl -u kubelet -f                      # follow live while restarting
journalctl -u kubelet --since "10 min ago"
journalctl -u kubelet | grep -i <pod-or-file-name>
journalctl -u kubelet -p err                  # errors only, cuts the noise
```

`--no-pager` matters in scripts and under exam pressure: no less(1)
to quit out of.
