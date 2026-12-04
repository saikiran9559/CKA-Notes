# Troubleshooting (30%)

One file per topic in this folder; the checklist below links to a
topic's notes once they exist. Debugging write-ups go in
[02-scenarios.md](02-scenarios.md). Pre-exam revision plan with the
KodeKloud video/lab list:
[03-revision-checklist.md](03-revision-checklist.md).

## Checklist

- [ ] Troubleshoot clusters and nodes (NotReady node, kubelet down,
  certs expired, disk pressure)
- [ ] Troubleshoot cluster components:
  [01-component-locations.md](01-component-locations.md)
- [ ] Monitor cluster and application resource usage (kubectl top,
  metrics-server)
- [ ] Manage and evaluate container output streams (kubectl logs,
  crictl ps/logs, journalctl -u kubelet)
- [ ] Troubleshoot services and networking (endpoints empty, selector
  mismatch, DNS via CoreDNS, kube-proxy)
