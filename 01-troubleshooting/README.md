# Troubleshooting (30%)

One file per topic in this folder; the checklist below links to a
topic's notes once they exist. Debugging write-ups go in
[scenarios.md](scenarios.md).

## Checklist

- [ ] Troubleshoot clusters and nodes (NotReady node, kubelet down,
  certs expired, disk pressure)
- [ ] Troubleshoot cluster components:
  [component-locations.md](component-locations.md)
- [ ] Monitor cluster and application resource usage (kubectl top,
  metrics-server)
- [ ] Manage and evaluate container output streams (kubectl logs,
  crictl ps/logs, journalctl -u kubelet)
- [ ] Troubleshoot services and networking (endpoints empty, selector
  mismatch, DNS via CoreDNS, kube-proxy)
